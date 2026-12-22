// Material API retained for the pinned Flutter SDK.
// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:statoo/core/theme/app_colors.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/sessions/application/session_preparation_provider.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';
import 'package:statoo/features/sessions/presentation/new_session_screen.dart';
import 'package:statoo/features/settings/application/settings_provider.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/team/application/team_provider.dart';

import '../../support/composition_test_actions.dart';
import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart';
import 'support/preparation_fixture.dart';

class _Permission extends Notifier<bool> {
  @override
  bool build() => true;
  bool get allowed => state;
  set allowed(bool value) => state = value;
}

final _permissionProvider = NotifierProvider<_Permission, bool>(
  _Permission.new,
);
typedef Harness = ({
  ProviderContainer container,
  PreparationController controller,
  GoRouter router,
});
Future<Harness> _mount(
  WidgetTester t, {
  PreparationRepository? repo,
  double width = 393,
  double scale = 1,
  bool dark = false,
  Session? active,
  DateTime? now,
  DateTime Function()? clock,
}) async {
  t.view.physicalSize = Size(width, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final repository = repo ?? PreparationRepository();
  final roster = preparationPlayers();
  late PreparationController controller;
  final c = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      activeTeamIdProvider.overrideWith(
        () => ActiveTeamIdNotifier(initialValue: 'a'),
      ),
      canWriteProvider('sport')
          .overrideWith((ref) => ref.watch(_permissionProvider)),
      canWriteProvider('members').overrideWithValue(false),
      playersListProvider.overrideWith(() => PreparationPlayers(roster)),
      sessionsRepositoryProvider.overrideWithValue(repository),
      sessionsControllerProvider.overrideWith(
        (ref) => controller = PreparationController(ref),
      ),
      activeDraftSessionProvider.overrideWith((ref) async => active),
      nextSessionReferenceProvider.overrideWith((ref, date) async => 'qa-ref'),
      minPlayersPerSessionProvider.overrideWith(
        () => MinPlayersNotifier(initialValue: 2),
      ),
      tournamentDrawPointsProvider.overrideWith(
        () => TournamentDrawPointsNotifier(initialValue: 1),
      ),
      preparationClockProvider.overrideWithValue(
        clock ?? () => now ?? fixtureNow,
      ),
    ],
  );
  // Eagerly initialize this provider before mounting the router.
  // ignore: cascade_invocations
  c.read(sessionsControllerProvider);

  addTearDown(c.dispose);
  final router = GoRouter(
    initialLocation: '/new',
    routes: [
      GoRoute(path: '/new', builder: (_, _) => const NewSessionScreen()),
      GoRoute(
        path: '/seances',
        builder: (_, _) => const Scaffold(body: Text('Liste')),
      ),
      GoRoute(
        path: '/seances/created',
        builder: (_, _) => const Scaffold(body: Text('Créée')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(
        routerConfig: router,
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        locale: const Locale('fr', 'FR'),
        supportedLocales: const [Locale('fr', 'FR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            alwaysUse24HourFormat: true,
          ),
          child: RepaintBoundary(
            key: const ValueKey('sport_capture'),
            child: child,
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  return (container: c, controller: controller, router: router);
}

Future<void> _reveal(
  WidgetTester t,
  Finder target, {
  bool settle = true,
}) async {
  Future<void> frame() async {
    if (settle) {
      await t.pumpAndSettle();
    } else {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  if (target.evaluate().isNotEmpty) {
    await Scrollable.ensureVisible(t.element(target), alignment: .2);
    await frame();
    if (target.hitTestable().evaluate().isNotEmpty) return;
  }
  final scrolling = t
      .stateList<ScrollableState>(find.byType(Scrollable))
      .firstWhere((s) => s.axisDirection == AxisDirection.down);
  scrolling.position.jumpTo(scrolling.position.minScrollExtent);
  await frame();
  for (var i = 0; i < 110; i++) {
    if (target.evaluate().isNotEmpty) {
      await Scrollable.ensureVisible(t.element(target), alignment: .2);
      await frame();
      if (target.hitTestable().evaluate().isNotEmpty) return;
    }
    final p = scrolling.position;
    p.jumpTo((p.pixels + 120).clamp(p.minScrollExtent, p.maxScrollExtent));
    await frame();
  }
  expect(target.hitTestable(), findsOneWidget);
}

Future<void> _step2(WidgetTester t, {bool settle = true}) async {
  await _reveal(t, find.text('Continuer'));
  await t.tap(find.text('Continuer'));
  if (settle) {
    await t.pumpAndSettle();
  } else {
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _present(String name) => find.byWidgetPredicate(
  (w) => w is Text && w.semanticsLabel == 'Marquer $name présent',
);
Finder _assigned(String name) => find.ancestor(
  of: find.byWidgetPredicate(
    (w) => w is Text && w.semanticsLabel == 'Équipe A pour $name',
  ),
  matching: find.byType(SegmentedButton<String>),
);
Future<void> _select(WidgetTester t, String name) async {
  final target = _present(name);
  await _reveal(t, target);
  await t.tap(target);
  await t.pumpAndSettle();
}

void _whole(WidgetTester t, Finder f, String word) {
  final p = t.renderObject<RenderParagraph>(f);
  final start = p.text.toPlainText().indexOf(word);
  expect(start, greaterThanOrEqualTo(0));
  expect(
    p
        .getBoxesForSelection(
          TextSelection(baseOffset: start, extentOffset: start + word.length),
        )
        .length,
    1,
    reason: 'Mot entier : $word',
  );
}

void main() {
  setUpAll(initializeV2Fonts);
  testWidgets('V2 dates rapides réelles, heure conservée et fin année', (
    t,
  ) async {
    var now = DateTime(2030, 12, 31, 18, 42);
    await _mount(t, clock: () => now);
    await _reveal(t, find.text('Demain'));
    await t.tap(find.text('Demain'));
    await t.pumpAndSettle();
    expect(find.text('01/01/2031'), findsOneWidget);
    expect(find.text('18:42'), findsOneWidget);
    await t.tap(find.text('Aujourd’hui'));
    await t.pumpAndSettle();
    expect(find.text('31/12/2030'), findsOneWidget);
    now = DateTime(2030, 12, 31, 23, 1);
    await t.tap(find.text('Maintenant'));
    await t.pumpAndSettle();
    expect(find.text('23:01'), findsOneWidget);
    await _reveal(t, find.text('Date'));
    await t.tap(find.text('Date'));
    await t.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  testWidgets('V2 format lisible et palette du groupe à grand texte', (
    t,
  ) async {
    await _mount(t, width: 320, scale: 2);
    final finder = find.byType(SegmentedButton<SessionType>);
    await _reveal(t, finder);
    final segment = t.widget<SegmentedButton<SessionType>>(finder);
    expect(
      segment.style?.backgroundColor?.resolve({WidgetState.selected}),
      t.element(finder).colors.primary500.withValues(alpha: .15),
    );
    final label = find.text('Match (2 équipes)');
    final paragraph = t.renderObject<RenderParagraph>(label);
    expect(
      (paragraph.text as TextSpan).style?.fontFamily,
      startsWith('Poppins'),
    );
    _whole(t, label, 'équipes');
    expect(
      t.getRect(label).bottom,
      lessThanOrEqualTo(t.getRect(finder).bottom),
    );
  });
  for (final dark in [false, true]) {
    testWidgets('V2 champs Date lisibles sombre=$dark', (t) async {
      await _mount(t, width: 320, scale: 2, dark: dark);
      await _reveal(t, find.byKey(const ValueKey('preparation-date-card')));
      _whole(t, find.text('Date'), 'Date');
      _whole(t, find.text('31/12/2026'), '31/12/2026');
    });
    testWidgets('V2 commandes composition 48dp et Poppins sombre=$dark', (
      t,
    ) async {
      await _mount(t, width: 320, scale: 2, dark: dark);
      await _step2(t);
      await _reveal(t, find.text('Reprendre les 3 joueurs'));
      await t.tap(find.text('Reprendre les 3 joueurs'));
      await t.pumpAndSettle();
      await _reveal(t, _assigned('Alice'));
      expect(t.getSize(_assigned('Alice')).height, greaterThanOrEqualTo(48));
      final label = find.byWidgetPredicate(
        (w) => w is Text && w.semanticsLabel == 'Équipe A pour Alice',
      );
      final paragraph = t.renderObject<RenderParagraph>(
        find.descendant(of: label, matching: find.byType(RichText)),
      );
      expect(
        (paragraph.text as TextSpan).style?.fontFamily,
        startsWith('Poppins'),
      );
    });
  }
  testWidgets('V2 reprise d’un seul joueur : libellé singulier réel', (
    t,
  ) async {
    final repo = PreparationRepository()
      ..participants = [preparationParticipant('alice')];
    final h = await _mount(t, repo: repo);
    await _step2(t);
    await _reveal(t, find.text('Reprendre 1 joueur'));
    await t.tap(find.text('Reprendre 1 joueur'));
    await t.pumpAndSettle();
    expect(find.text('1/4 présents'), findsOneWidget);
    expect(h.controller.calls, 0);
  });
  for (final picker in ['Date', 'Heure']) {
    testWidgets(
      'V2 sélecteur $picker respecte le thème clair et ignore ancien groupe',
      (t) async {
        final h = await _mount(t);
        await t.tap(find.text(picker));
        await t.pumpAndSettle();
        final dialog = picker == 'Date'
            ? find.byType(DatePickerDialog)
            : find.byType(TimePickerDialog);
        expect(
          Theme.of(t.element(dialog)).colorScheme.brightness,
          Brightness.light,
        );
        h.container.read(activeTeamIdProvider.notifier).state = 'b';
        await t.pumpAndSettle();
        await t.tap(find.text('OK'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        expect(find.text('Quand joue-t-on ?'), findsOneWidget);
      },
    );
  }
  testWidgets('V2 reprise réelle sans affectation historique ni démarrage', (
    t,
  ) async {
    final h = await _mount(t);
    await _step2(t);
    final action = find.text('Reprendre les 3 joueurs');
    await _reveal(t, action);
    await t.tap(action);
    await t.pumpAndSettle();
    expect(h.controller.calls, 0);
    expect(find.text('3/4 présents'), findsOneWidget);
    await _reveal(t, find.byKey(const ValueKey('composition-draw')));
    expect(find.byType(AlertDialog), findsNothing);
    await _reveal(t, _assigned('Alice'));
    expect(
      t.widget<SegmentedButton<String>>(_assigned('Alice')).selected,
      isEmpty,
    );
    expect(find.byTooltip('Retirer archived de la séance'), findsNothing);
  });
  for (final accept in [false, true]) {
    testWidgets(
      'V2 confirmation conserve recherche et affectations communes accept=$accept',
      (t) async {
        await _mount(t);
        await _step2(t);
        await _select(t, 'Alice');
        await _reveal(t, _assigned('Alice'));
        t
            .widget<SegmentedButton<String>>(_assigned('Alice'))
            .onSelectionChanged!({'A'});
        await t.pumpAndSettle();
        await _select(t, 'Dexter');
        final search = find.byType(TextField).first;
        await _reveal(t, search);
        await t.enterText(search, 'Alice');
        await t.pumpAndSettle();
        final action = find.text('Reprendre les 3 joueurs');
        await _reveal(t, action);
        await t.tap(action);
        await t.pumpAndSettle();
        expect(find.text('Remplacer les présents ?'), findsOneWidget);
        await t.tap(
          find.widgetWithText(TextButton, accept ? 'Remplacer' : 'Annuler'),
        );
        await t.pumpAndSettle();
        await _reveal(t, search);
        expect(t.widget<TextField>(search).controller?.text, 'Alice');
        expect(
          find.textContaining(accept ? '3 au total' : '2 au total'),
          findsOneWidget,
        );
        await _reveal(t, _assigned('Alice'));
        expect(t.widget<SegmentedButton<String>>(_assigned('Alice')).selected, {
          'A',
        });
      },
    );
  }
  testWidgets('V2 double clic ne crée qu’une confirmation', (t) async {
    await _mount(t);
    await _step2(t);
    await _select(t, 'Dexter');
    final action = find.widgetWithText(
      OutlinedButton,
      'Reprendre les 3 joueurs',
    );
    await _reveal(t, action);
    final callback = t.widget<OutlinedButton>(action).onPressed!;
    callback();
    callback();
    await t.pumpAndSettle();
    expect(find.text('Remplacer les présents ?'), findsOneWidget);
  });
  for (final firstAccept in [false, true]) {
    testWidgets('V2 décision unique du dialogue accept=$firstAccept', (
      t,
    ) async {
      final h = await _mount(t);
      await _step2(t);
      await _select(t, 'Dexter');
      await _reveal(t, find.text('Reprendre les 3 joueurs'));
      await t.tap(find.text('Reprendre les 3 joueurs'));
      await t.pumpAndSettle();
      final accept = t
          .widget<TextButton>(find.widgetWithText(TextButton, 'Remplacer'))
          .onPressed!;
      final cancel = t
          .widget<TextButton>(find.widgetWithText(TextButton, 'Annuler'))
          .onPressed!;
      (firstAccept ? accept : cancel)();
      // Reuse a queued callback during dismissal, before the route is disposed.
      accept();
      cancel();
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.byType(NewSessionScreen), findsOneWidget);
      expect(h.router.routeInformationProvider.value.uri.path, '/new');
      expect(
        find.text(firstAccept ? '3/4 présents' : '1/4 présents'),
        findsOneWidget,
      );
      expect(h.controller.calls, 0);
    });
  }
  for (final change in ['group', 'role', 'roster', 'archived']) {
    testWidgets('V2 confirmation périmée $change ne remplace pas les choix', (
      t,
    ) async {
      final repo = PreparationRepository();
      final h = await _mount(t, repo: repo);
      await _step2(t);
      await _select(t, 'Dexter');
      await _reveal(t, find.text('Reprendre les 3 joueurs'));
      await t.tap(find.text('Reprendre les 3 joueurs'));
      await t.pumpAndSettle();
      switch (change) {
        case 'group':
          h.container.read(activeTeamIdProvider.notifier).state = 'b';
        case 'role':
          h.container.read(_permissionProvider.notifier).allowed = false;
        case 'roster':
          repo.participants = [preparationParticipant('bob')];
          h.container.invalidate(previousRosterProvider);
          await h.container.read(previousRosterProvider.future);
        case 'archived':
          final players = (h.container.read(
            playersListProvider.notifier,
          ) as PreparationPlayers).players;
          players[players.indexWhere((p) => p.id == 'alice')] = players
              .firstWhere((p) => p.id == 'alice')
              .copyWith(isActive: false);
          h.container.invalidate(playersListProvider);
          h.container.invalidate(previousRosterProvider);
          await h.container.read(previousRosterProvider.future);
      }
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(TextButton, 'Remplacer'));
      await t.pumpAndSettle();
      expect(h.controller.calls, 0);
      expect(t.takeException(), isNull);
      if (change == 'group') {
        expect(find.text('Quand joue-t-on ?'), findsOneWidget);
      } else {
        h.container.read(_permissionProvider.notifier).allowed = true;
        await t.pumpAndSettle();
        await _reveal(t, find.byTooltip('Retirer Dexter de la séance'));
        expect(find.byTooltip('Retirer Dexter de la séance'), findsOneWidget);
      }
    });
  }
  for (final state in ['empty', 'noActive', 'error', 'loading']) {
    testWidgets('V2 état de reprise $state et sélection manuelle disponible', (
      t,
    ) async {
      final repo = PreparationRepository();
      final gate = Completer<List<SessionSummaryItem>>();
      if (state == 'empty') repo.summaries = [];
      if (state == 'noActive') {
        repo.participants = [preparationParticipant('archived')];
      }
      if (state == 'error') repo.fail = true;
      if (state == 'loading') repo.historyGate = gate;
      await _mount(t, repo: repo);
      await _step2(t, settle: state != 'loading');
      if (state == 'error') {
        final retry = find.text('Réessayer la reprise');
        await _reveal(t, retry);
        expect(find.textContaining('PRIVATE'), findsNothing);
        repo.fail = false;
        await t.tap(retry);
        await t.pumpAndSettle();
        expect(find.text('Reprendre les 3 joueurs'), findsOneWidget);
      } else if (state == 'loading') {
        expect(
          find.text('Chargement de l’effectif précédent…'),
          findsOneWidget,
        );
        expect(find.textContaining('Reprendre les'), findsNothing);
        await _reveal(t, _present('Alice'), settle: false);
        await t.tap(_present('Alice'));
        await t.pump();
        gate.complete(repo.summaries);
        await t.pumpAndSettle();
      } else {
        expect(
          find.text(
            state == 'empty'
                ? 'Aucune séance clôturée à reprendre.'
                : 'Aucun joueur actif de cette séance à reprendre.',
          ),
          findsOneWidget,
        );
        await _select(t, 'Alice');
        expect(find.byTooltip('Retirer Alice de la séance'), findsOneWidget);
      }
    });
  }
  for (final tournament in [false, true]) {
    for (final draft in [false, true]) {
      testWidgets(
        'V2 reprise puis tirage et validation conservés tournoi=$tournament brouillon=$draft',
        (t) async {
          final h = await _mount(
            t,
            active: draft ? Session(id: 'active', playedAt: fixtureNow) : null,
          );
          expect(
            t
                .getSize(find.byKey(const ValueKey('session-scroll-content')))
                .width,
            lessThanOrEqualTo(760),
          );
          await _reveal(t, find.text('Demain'));
          await t.tap(find.text('Demain'));
          await t.pumpAndSettle();
          if (tournament) {
            final segment = find.byType(SegmentedButton<SessionType>);
            await _reveal(t, segment);
            await t.tap(find.text('Tournoi (3 équipes)'));
            await t.pumpAndSettle();
          }
          await _step2(t);
          await _reveal(t, find.text('Reprendre les 3 joueurs'));
          await t.tap(find.text('Reprendre les 3 joueurs'));
          await t.pumpAndSettle();
          expect(h.controller.calls, 0);
          await _reveal(t, find.byKey(const ValueKey('composition-draw')));
          await drawComposition(t);
          await t.pumpAndSettle();
          final start = find.text(
            draft ? 'Enregistrer en brouillon' : 'Débuter la séance',
          );
          await _reveal(t, start);
          await t.tap(start);
          await t.pumpAndSettle();
          expect(h.controller.calls, 1);
          expect(h.controller.playedAt, DateTime(2027, 1, 1, 18, 42));
          expect(h.controller.assignments?.keys.toSet(), {
            'alice',
            'bob',
            'chloe',
          });
          expect(
            h.controller.type,
            tournament ? SessionType.tournament3 : SessionType.classic2,
          );
          expect(h.controller.immediately, !draft);
          expect(find.text('Créée'), findsOneWidget);
        },
      );
    }
  }
  for (final dark in [false, true]) {
    testWidgets('V2 confirmation lisible à 320/200 sombre=$dark', (t) async {
      await _mount(t, width: 320, scale: 2, dark: dark);
      await _step2(t);
      await _select(t, 'Dexter');
      await _reveal(t, find.text('Reprendre les 3 joueurs'));
      await t.tap(find.text('Reprendre les 3 joueurs'));
      await t.pumpAndSettle();
      _whole(t, find.text('Remplacer les présents ?'), 'Remplacer');
      final body = find.textContaining(
        'Les affectations des joueurs conservés',
      );
      _whole(t, body, 'affectations');
      await captureSport(
        t,
        'confirmation-320-2.0-${dark ? 'sombre' : 'clair'}',
      );
      expect(t.takeException(), isNull);
    });
  }
  for (final width in [320.0, 393.0, 1440.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final dark in [false, true]) {
        testWidgets('V2 préparation cadrée $width $scale $dark', (t) async {
          await _mount(t, width: width, scale: scale, dark: dark);
          expect(
            t
                .getSize(find.byKey(const ValueKey('session-scroll-content')))
                .width,
            lessThanOrEqualTo(760),
          );
          await _reveal(t, find.text('Demain'));
          _whole(t, find.text('Aujourd’hui'), 'Aujourd’hui');
          await _reveal(t, find.byKey(const ValueKey('preparation-date-card')));
          await captureSport(
            t,
            'date-${width.toInt()}-$scale-${dark ? 'sombre' : 'clair'}',
          );
          await _step2(t);
          final restore = find.text('Reprendre les 3 joueurs');
          await _reveal(t, restore);
          _whole(t, restore, 'Reprendre');
          _whole(t, restore, 'joueurs');
          await _reveal(
            t,
            find.byKey(const ValueKey('preparation-roster-card')),
          );
          await captureSport(
            t,
            'effectif-${width.toInt()}-$scale-${dark ? 'sombre' : 'clair'}',
          );
          expect(t.takeException(), isNull);
          await t.tap(restore);
          await t.pumpAndSettle();
          await _reveal(t, find.byKey(const ValueKey('composition-draw')));
          await captureSport(
            t,
            'repris-${width.toInt()}-$scale-${dark ? 'sombre' : 'clair'}',
          );
          expect(t.takeException(), isNull);
        });
      }
    }
  }
}
