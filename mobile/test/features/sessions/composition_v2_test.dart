import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/core/widgets/primary_button.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/players/domain/player.dart';
import 'package:statoo/features/sessions/application/session_preparation_provider.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_team_names.dart';
import 'package:statoo/features/sessions/presentation/new_session_screen.dart';
import 'package:statoo/features/sessions/presentation/team_appearance_editor.dart';
import 'package:statoo/features/settings/application/settings_provider.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/shared/data/shared_service.dart';
import 'package:statoo/features/team/application/team_provider.dart';

import '../../support/composition_test_actions.dart';
import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart';

class Group extends ActiveTeamIdNotifier {
  Group() : super(initialValue: 'g');
  String? get selected => state;
  set selected(String? v) => state = v;
}

class Permission extends Notifier<bool> {
  @override
  bool build() => true;
  bool get allowed => state;
  set allowed(bool v) => state = v;
}

final permissionProvider = NotifierProvider<Permission, bool>(Permission.new);

SharedService qaService() => SharedService(AppDatabase.instance)
  ..baseUrl = 'https://qa.invalid'
  ..token = 'qa-token'
  ..identity = {
    'group_id': 'g',
    'account': {
      'id': 'qa-account',
      'roles': ['ADMIN'],
    },
  };

class Connection extends Notifier<SharedService> {
  @override
  SharedService build() {
    final service = qaService();
    ref.onDispose(service.dispose);
    return service;
  }

  void replace() {
    final service = qaService();
    ref.onDispose(service.dispose);
    state = service;
  }
}

final connectionProvider = NotifierProvider<Connection, SharedService>(
  Connection.new,
);
void changeConnection(Harness h, String part) {
  final service = h.container.read(connectionProvider);
  switch (part) {
    case 'service':
      h.container.read(connectionProvider.notifier).replace();
    case 'identity':
      service.identity = Map.of(service.identity!);
    case 'account':
      (service.identity!['account'] as Map)['id'] = 'another-account';
    case 'token':
      service.token = 'renewed-qa-token';
    case 'url':
      service.baseUrl = 'https://other-qa.invalid';
    case 'remote-group':
      service.identity!['group_id'] = 'other';
  }
}

class Players extends PlayersNotifier {
  Players(this.owner);
  final Harness owner;
  @override
  Future<List<Player>> build() async {
    if (owner.playersState == 'loading') return await owner.playersGate.future;
    if (owner.playersState == 'error') throw Exception('PRIVATE_PLAYERS');
    return owner.roster;
  }
}

typedef Creation = ({
  Map<String, String> assignments,
  Map<String, String> names,
  Map<String, int> colors,
  bool immediately,
});

class Recorder extends SessionsController {
  Recorder(super._ref);
  final records = <Creation>[];
  Completer<void>? gate;
  bool fail = false;
  @override
  Future<String> createDraftSession({
    required DateTime playedAt,
    required bool isRanked,
    required bool allowUnevenTeams,
    required Map<String, String> playerTeamAssignments,
    SessionType sessionType = SessionType.classic2,
    int drawPoints = 1,
    bool startImmediately = true,
    Map<String, String> teamNames = const {},
    Map<String, int> teamColors = const {},
    String? occurrenceId,
  }) async {
    records.add((
      assignments: playerTeamAssignments,
      names: teamNames,
      colors: teamColors,
      immediately: startImmediately,
    ));
    await gate?.future;
    if (fail) throw Exception('PRIVATE_STORE');
    return 'created';
  }
}

class Harness {
  late final ProviderContainer container;
  late final GoRouter router;
  late Recorder recorder;
  String playersState = 'ok';
  String activeState = 'ok';
  String referenceState = 'ok';
  Session? active;
  int minimum = 2;
  final activeGate = Completer<Session?>();
  final playersGate = Completer<List<Player>>();
  Completer<String>? referenceGate;
  List<Player> roster = [
    for (final (id, name) in [
      ('a', 'Jean-Baptiste du quartier particulièrement célèbre'),
      ('b', 'Boris'),
      ('c', 'Chloé'),
      ('d', 'Dina'),
      ('e', 'Émile'),
      ('f', 'Farid'),
      ('archived', 'Archivé'),
      ('foreign', 'Autre groupe'),
    ])
      Player(
        id: id,
        teamId: id == 'foreign' ? 'other' : 'g',
        name: name,
        isActive: id != 'archived',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      ),
  ];
  Future<void> mount(
    WidgetTester t, {
    double width = 393,
    double scale = 1,
    bool dark = false,
    bool tour = false,
    bool uneven = false,
  }) async {
    t.view.physicalSize = Size(width, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        activeTeamIdProvider.overrideWith(Group.new),
        sharedServiceProvider.overrideWith((r) => r.watch(connectionProvider)),
        canWriteProvider('sport')
            .overrideWith((r) => r.watch(permissionProvider)),
        canWriteProvider('members').overrideWithValue(false),
        playersListProvider.overrideWith(() => Players(this)),
        previousRosterProvider.overrideWith((r) async => null),
        sessionsControllerProvider.overrideWith((r) => recorder = Recorder(r)),
        activeDraftSessionProvider.overrideWith((r) async {
          if (activeState == 'loading') return await activeGate.future;
          if (activeState == 'error') throw Exception('PRIVATE_ACTIVE');
          return active;
        }),
        nextSessionReferenceProvider.overrideWith((r, date) async {
          if (referenceState == 'error') throw Exception('PRIVATE_REFERENCE');
          return referenceGate != null ? await referenceGate!.future : 'qa-ref';
        }),
        minPlayersPerSessionProvider.overrideWith(
          () => MinPlayersNotifier(initialValue: minimum),
        ),
        tournamentDrawPointsProvider.overrideWith(
          () => TournamentDrawPointsNotifier(initialValue: 1),
        ),
        preparationClockProvider.overrideWithValue(
          () => DateTime(2026, 12, 31, 18, 42),
        ),
      ],
    );
    container.read(sessionsControllerProvider);
    addTearDown(container.dispose);
    router = GoRouter(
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
        GoRoute(
          path: '/other',
          builder: (_, _) => const Scaffold(body: Text('Autre écran')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: RepaintBoundary(
          key: const ValueKey('sport_capture'),
          child: MaterialApp.router(
            routerConfig: router,
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            locale: const Locale('fr', 'FR'),
            supportedLocales: const [Locale('fr', 'FR')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (c, child) => MediaQuery(
              data: MediaQuery.of(c)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    if (tour) {
      final f = find.byType(SegmentedButton<SessionType>);
      await reveal(t, f);
      t.widget<SegmentedButton<SessionType>>(f).onSelectionChanged!({
        SessionType.tournament3,
      });
      await t.pumpAndSettle();
    }
    if (uneven) {
      final f = find.widgetWithText(
        SwitchListTile,
        'Autoriser équipes inégales',
      );
      await reveal(t, f);
      t.widget<SwitchListTile>(f).onChanged!(true);
      await t.pumpAndSettle();
    }
    await tap(t, find.text('Continuer'), settle: playersState != 'loading');
  }

  String? get group => container.read(activeTeamIdProvider);
  set group(String? value) =>
      (container.read(activeTeamIdProvider.notifier) as Group).selected = value;
  bool get permission => container.read(permissionProvider);
  set permission(bool value) =>
      container.read(permissionProvider.notifier).allowed = value;
  void refreshPlayers() => container.invalidate(playersListProvider);
  void refreshActive() => container.invalidate(activeDraftSessionProvider);
}

Future<void> reveal(WidgetTester t, Finder f, {bool settle = true}) async {
  if (f.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      f,
      250,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await Scrollable.ensureVisible(t.element(f), alignment: .5);
  if (settle) {
    await t.pumpAndSettle();
  } else {
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tap(WidgetTester t, Finder f, {bool settle = true}) async {
  await reveal(t, f, settle: settle);
  await t.tap(f);
  if (settle) {
    await t.pumpAndSettle();
  } else {
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder segment(String name) => find.ancestor(
  of: find.byWidgetPredicate(
    (w) => w is Text && w.semanticsLabel == 'Équipe A pour $name',
  ),
  matching: find.byType(SegmentedButton<String>),
);
Future<void> assign(WidgetTester t, String name, String team) async {
  final f = segment(name);
  await reveal(t, f);
  t.widget<SegmentedButton<String>>(f).onSelectionChanged!({team});
  await t.pumpAndSettle();
}

Future<void> all(WidgetTester t) => tap(t, find.text('Tout cocher'));
Future<PrimaryButton> submit(WidgetTester t, {bool settle = true}) async {
  final f = find.byKey(const ValueKey('composition-submit'));
  await reveal(t, f, settle: settle);
  return t.widget<PrimaryButton>(f);
}

Future<Map<String, String>> assignment(
  WidgetTester t,
  Harness h, {
  bool settle = true,
}) async {
  final eligible = h.roster
      .where((p) => p.teamId == 'g' && p.isActive)
      .toList();
  if (eligible.isNotEmpty) {
    await reveal(t, segment(eligible.first.name), settle: settle);
  }
  return {
    for (final p in eligible)
      if (segment(p.name).evaluate().isNotEmpty &&
          t
              .widget<SegmentedButton<String>>(segment(p.name))
              .selected
              .isNotEmpty)
        p.id: t
            .widget<SegmentedButton<String>>(segment(p.name))
            .selected
            .single,
  };
}

Set<String> names() =>
    sessionTeamNames.where((n) => find.text(n).evaluate().isNotEmpty).toSet();
void main() {
  setUpAll(initializeV2Fonts);
  for (final part in [
    'service',
    'identity',
    'account',
    'token',
    'url',
    'remote-group',
  ]) {
    for (final operation in ['draw', 'clear', 'reference', 'write']) {
      testWidgets('CO09 connection $part changes during $operation', (t) async {
        final h = Harness();
        if (operation == 'reference') h.referenceGate = Completer<String>();
        await h.mount(t);
        await all(t);
        await drawComposition(t);
        if (operation == 'draw' || operation == 'clear') {
          for (final p in h.roster.where(
            (p) => p.teamId == 'g' && p.isActive,
          )) {
            await assign(t, p.name, 'A');
          }
          final before = await assignment(t, h);
          await tap(
            t,
            find.byKey(
              ValueKey(
                operation == 'draw' ? 'composition-draw' : 'composition-clear',
              ),
            ),
          );
          changeConnection(h, part);
          await tap(
            t,
            find.widgetWithText(
              FilledButton,
              operation == 'draw' ? 'Relancer' : 'Effacer les affectations',
            ),
          );
          expect(await assignment(t, h), before);
          expect(h.recorder.records, isEmpty);
        } else {
          if (operation == 'write') h.recorder.gate = Completer<void>();
          (await submit(t)).onPressed!();
          await t.pump();
          changeConnection(h, part);
          if (operation == 'reference') {
            h.referenceGate!.complete('qa-ref');
          } else {
            h.recorder.gate!.complete();
          }
          await t.pumpAndSettle();
          expect(find.text('Créée'), findsNothing);
          expect(
            h.recorder.records,
            operation == 'reference' ? isEmpty : hasLength(1),
          );
        }
        expect(h.router.routeInformationProvider.value.uri.path, '/new');
      });
    }
  }
  for (final tour in [false, true]) {
    for (final width in [320.0, 393.0, 1280.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final dark in [false, true]) {
          testWidgets(
            'CO01 full composition tour=$tour width=$width scale=$scale dark=$dark',
            (t) async {
              final h = Harness();
              await h.mount(
                t,
                width: width,
                scale: scale,
                dark: dark,
                tour: tour,
              );
              expect(
                find.byKey(const ValueKey('composition-overview')),
                findsOneWidget,
              );
              expect((await submit(t)).onPressed, isNull);
              expect(find.text('Autre groupe'), findsNothing);
              expect(find.text('Archivé'), findsNothing);
              await reveal(t, find.text('Composition des équipes'));
              await captureSport(
                t,
                'composition-$tour-$width-$scale-$dark-opening',
              );
              await all(t);
              await drawComposition(t);
              expect((await submit(t)).onPressed, isNotNull);
              expect(names(), hasLength(tour ? 3 : 2));
              for (final k in ['composition-draw', 'composition-clear']) {
                final f = find.byKey(ValueKey(k));
                await reveal(t, f);
                expect(t.getSize(f).height, greaterThanOrEqualTo(48));
              }
              await reveal(
                t,
                find.byKey(const ValueKey('composition-overview')),
              );
              await captureSport(
                t,
                'composition-$tour-$width-$scale-$dark-drawn',
              );
              final person = find.text(h.roster.first.name);
              await reveal(t, person);
              await captureSport(
                t,
                'composition-$tour-$width-$scale-$dark-players',
              );
              final p = t.renderObject<RenderParagraph>(
                find.descendant(of: person, matching: find.byType(RichText)),
              );
              final start = h.roster.first.name.indexOf('particulièrement');
              expect(
                p.getBoxesForSelection(
                  TextSelection(
                    baseOffset: start,
                    extentOffset: start + 'particulièrement'.length,
                  ),
                ),
                hasLength(1),
              );
              await reveal(t, find.byKey(const ValueKey('composition-submit')));
              expect(
                find.byKey(const ValueKey('composition-submit')).hitTestable(),
                findsOneWidget,
              );
              await captureSport(
                t,
                'composition-$tour-$width-$scale-$dark-submit',
              );
              expect(t.takeException(), isNull);
              expect(h.recorder.records, isEmpty);
            },
          );
        }
      }
    }
  }
  for (final tour in [false, true]) {
    testWidgets('CO02 draw includes selected outside search tour=$tour', (
      t,
    ) async {
      final h = Harness();
      await h.mount(t, tour: tour);
      await all(t);
      final before = names();
      final search = find.byType(TextField);
      await reveal(t, search);
      await t.enterText(search, 'Boris');
      await t.pumpAndSettle();
      await drawComposition(t);
      expect(t.widget<TextField>(search).controller!.text, 'Boris');
      expect(h.recorder.records, isEmpty);
      expect(names(), before);
      await tap(t, find.byTooltip('Effacer la recherche'));
      final a = await assignment(t, h);
      expect(a.keys.toSet(), {'a', 'b', 'c', 'd', 'e', 'f'});
      for (final team in tour ? ['A', 'B', 'C'] : ['A', 'B']) {
        expect(a.values.where((v) => v == team).length, tour ? 2 : 3);
      }
    });
  }
  for (final operation in ['draw', 'clear']) {
    for (final choice in ['cancel', 'confirm', 'barrier']) {
      testWidgets('CO03 $operation decision $choice', (t) async {
        final h = Harness();
        await h.mount(t);
        await all(t);
        await drawComposition(t);
        final before = await assignment(t, h);
        final oldNames = names();
        await tap(
          t,
          find.byKey(
            ValueKey(
              operation == 'draw' ? 'composition-draw' : 'composition-clear',
            ),
          ),
        );
        expect(find.byType(AlertDialog), findsOneWidget);
        if (choice == 'barrier') {
          await t.tapAt(const Offset(3, 3));
          await t.pumpAndSettle();
        } else {
          await tap(
            t,
            find.widgetWithText(
              choice == 'confirm' ? FilledButton : TextButton,
              choice == 'confirm'
                  ? (operation == 'draw'
                        ? 'Relancer'
                        : 'Effacer les affectations')
                  : 'Conserver les équipes',
            ),
          );
        }
        if (choice == 'confirm' && operation == 'clear') {
          expect(await assignment(t, h), isEmpty);
          expect(find.text('6/6 présents'), findsOneWidget);
          expect((await submit(t)).onPressed, isNull);
        } else if (choice != 'confirm') {
          expect(await assignment(t, h), before);
        } else {
          expect((await assignment(t, h)).length, 6);
        }
        expect(names(), oldNames);
        expect(h.recorder.records, isEmpty);
      });
    }
  }
  for (final cancelFirst in [false, true]) {
    testWidgets('CO03 first decision wins cancel=$cancelFirst', (t) async {
      final h = Harness();
      await h.mount(t);
      await all(t);
      await drawComposition(t);
      final before = await assignment(t, h);
      await tap(t, find.byKey(const ValueKey('composition-clear')));
      final confirm = t
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Effacer les affectations'),
          )
          .onPressed!;
      final cancel = t
          .widget<TextButton>(
            find.widgetWithText(TextButton, 'Conserver les équipes'),
          )
          .onPressed!;
      if (cancelFirst) {
        cancel();
        confirm();
      } else {
        confirm();
        confirm();
        cancel();
      }
      await t.pumpAndSettle();
      expect(h.router.routeInformationProvider.value.uri.path, '/new');
      expect(await assignment(t, h), cancelFirst ? before : isEmpty);
    });
  }
  for (final changed in ['group', 'permission', 'players']) {
    testWidgets('CO03 pending decision discards changed $changed', (t) async {
      final h = Harness();
      await h.mount(t);
      await all(t);
      await drawComposition(t);
      final before = await assignment(t, h);
      await tap(t, find.byKey(const ValueKey('composition-clear')));
      if (changed == 'group') {
        h.group = 'other';
      } else if (changed == 'permission') {
        h.permission = false;
      } else {
        h.roster = h.roster.where((p) => p.id != 'a').toList();
        h.refreshPlayers();
      }
      await t.pumpAndSettle();
      await tap(
        t,
        find.widgetWithText(FilledButton, 'Effacer les affectations'),
      );
      expect(h.recorder.records, isEmpty);
      if (changed == 'players') {
        expect((await assignment(t, h)).length, before.length - 1);
        expect(find.textContaining('indisponible'), findsWidgets);
      }
    });
  }
  testWidgets('CO04 minimum and unassigned explain disabled action', (t) async {
    final h = Harness();
    await h.mount(t);
    expect((await submit(t)).onPressed, isNull);
    expect(find.textContaining('au moins 2'), findsWidgets);
    await all(t);
    expect((await submit(t)).onPressed, isNull);
    expect(find.textContaining('assignés'), findsWidgets);
    await drawComposition(t);
    expect((await submit(t)).onPressed, isNotNull);
  });
  for (final tour in [false, true]) {
    for (final allow in [false, true]) {
      testWidgets('CO04 balance tour=$tour allow=$allow', (t) async {
        final h = Harness();
        await h.mount(t, tour: tour, uneven: allow);
        await all(t);
        for (final p in h.roster.take(6)) {
          await assign(t, p.name, 'A');
        }
        expect((await submit(t)).onPressed, allow ? isNotNull : isNull);
        if (!allow) {
          expect(find.textContaining("écart d'effectif"), findsWidgets);
        }
      });
    }
  }
  testWidgets('CO04 unavailable players explicit cleanup', (t) async {
    final h = Harness();
    await h.mount(t);
    await all(t);
    await drawComposition(t);
    final before = await assignment(t, h);
    h.roster = [
      for (final p in h.roster)
        if (p.id == 'a') p.copyWith(isActive: false) else p,
    ];
    h.refreshPlayers();
    await t.pumpAndSettle();
    expect((await submit(t)).onPressed, isNull);
    await tap(t, find.text('Retirer les joueurs indisponibles'));
    expect(await assignment(t, h), Map.of(before)..remove('a'));
    expect((await submit(t)).onPressed, isNotNull);
  });
  for (final state in ['loading', 'error']) {
    testWidgets('CO05 active session $state is never assumed absent', (
      t,
    ) async {
      final h = Harness()..activeState = state;
      await h.mount(t);
      await all(t);
      await drawComposition(t);
      expect((await submit(t)).onPressed, isNull);
      expect(h.recorder.records, isEmpty);
      await captureSport(t, 'composition-active-$state');
      if (state == 'error') {
        expect(find.textContaining('PRIVATE_'), findsNothing);
        h.activeState = 'ok';
        await tap(t, find.text('Réessayer la séance en cours'));
        expect((await submit(t)).onPressed, isNotNull);
      } else {
        h.activeGate.complete(null);
        await t.pumpAndSettle();
        expect((await submit(t)).onPressed, isNotNull);
      }
    });
  }
  for (final wasActive in [false, true]) {
    testWidgets(
      'CO05 fresh active status and sticky draft wasActive=$wasActive',
      (t) async {
        final h = Harness()
          ..referenceGate = Completer<String>()
          ..active = wasActive
              ? Session(id: 'active', playedAt: DateTime(2026))
              : null;
        await h.mount(t);
        await all(t);
        await drawComposition(t);
        await submit(t);
        await captureSport(t, 'composition-draft-$wasActive');
        (await submit(t)).onPressed!();
        await t.pump();
        h
          ..active = wasActive
              ? null
              : Session(id: 'new-active', playedAt: DateTime(2026))
          ..refreshActive();
        await t.pump();
        h.referenceGate!.complete('ref');
        await t.pumpAndSettle();
        expect(h.recorder.records.single.immediately, isFalse);
        expect(find.text('Créée'), findsOneWidget);
      },
    );
  }
  for (final changed in ['group', 'permission', 'players']) {
    testWidgets('CO06 context changes before reference $changed', (t) async {
      final h = Harness()..referenceGate = Completer<String>();
      await h.mount(t);
      await all(t);
      await drawComposition(t);
      (await submit(t)).onPressed!();
      await t.pump();
      if (changed == 'group') {
        h.group = 'other';
      } else if (changed == 'permission') {
        h.permission = false;
      } else {
        h.roster = h.roster.where((p) => p.id != 'a').toList();
        h.refreshPlayers();
      }
      await t.pump();
      h.referenceGate!.complete('ref');
      await t.pumpAndSettle();
      expect(h.recorder.records, isEmpty);
      expect(find.text('Créée'), findsNothing);
    });
  }
  testWidgets('CO06 one call immutable snapshot while saving', (t) async {
    final h = Harness();
    await h.mount(t);
    await all(t);
    await drawComposition(t);
    final before = await assignment(t, h);
    final actor = t
        .widget<SegmentedButton<String>>(segment(h.roster.first.name))
        .onSelectionChanged!;
    h.recorder.gate = Completer<void>();
    final callback = (await submit(t)).onPressed!;
    callback();
    callback();
    await t.pump();
    expect(h.recorder.records, hasLength(1));
    expect((await submit(t, settle: false)).isLoading, isTrue);
    await captureSport(t, 'composition-saving');
    actor({if (before['a'] == 'A') 'B' else 'A'});
    await t.pump();
    expect(h.recorder.records.single.assignments, before);
    expect(await assignment(t, h, settle: false), before);
    h.recorder.gate!.complete();
    await t.pumpAndSettle();
    expect(find.text('Créée'), findsOneWidget);
  });
  for (final where in ['group', 'page']) {
    testWidgets('CO06 write completion does not navigate after $where change', (
      t,
    ) async {
      final h = Harness();
      await h.mount(t);
      await all(t);
      await drawComposition(t);
      h.recorder.gate = Completer<void>();
      (await submit(t)).onPressed!();
      await t.pump();
      if (where == 'group') {
        h.group = 'other';
      } else {
        unawaited(h.router.push<void>('/other'));
      }
      await t.pump();
      h.recorder.gate!.complete();
      await t.pumpAndSettle();
      expect(find.text('Créée'), findsNothing);
      expect(h.recorder.records, hasLength(1));
    });
  }
  for (final failure in ['reference', 'store']) {
    testWidgets('CO06 $failure error recoverable without technical details', (
      t,
    ) async {
      final h = Harness();
      await h.mount(t);
      await all(t);
      await drawComposition(t);
      final before = await assignment(t, h);
      if (failure == 'reference') {
        h.referenceState = 'error';
        h.container.invalidate(nextSessionReferenceProvider);
        await t.pumpAndSettle();
      } else {
        h.recorder.fail = true;
      }
      (await submit(t)).onPressed!();
      await t.pumpAndSettle();
      expect(find.textContaining('PRIVATE_'), findsNothing);
      if (failure == 'reference') {
        expect(
          h.recorder.records,
          isEmpty,
          reason: 'Une référence en erreur ne doit pas réutiliser une valeur périmée.',
        );
      }
      expect((await submit(t)).onPressed, isNotNull);
      await captureSport(t, 'composition-error-$failure');
      expect(await assignment(t, h), before);
      h.recorder.fail = false;
      h.referenceState = 'ok';
      await t.pumpAndSettle();
      await tap(t, find.byKey(const ValueKey('composition-submit')));
      expect(find.text('Créée'), findsOneWidget);
    });
  }
  for (final state in ['loading', 'error', 'empty']) {
    testWidgets('CO07 roster state $state', (t) async {
      final h = Harness()..playersState = state == 'empty' ? 'ok' : state;
      if (state == 'empty') h.roster = [];
      await h.mount(t);
      expect((await submit(t, settle: state != 'loading')).onPressed, isNull);
      if (state == 'loading') {
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        h.playersGate.complete(h.roster);
        await t.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('composition-overview')),
          findsOneWidget,
        );
      } else if (state == 'error') {
        expect(find.textContaining('PRIVATE_'), findsNothing);
        h.playersState = 'ok';
        await tap(t, find.text('Réessayer l’effectif'));
        expect(
          find.byKey(const ValueKey('composition-overview')),
          findsOneWidget,
        );
      } else {
        expect(
          find.text("Il n'y a pas encore de joueurs dans l'effectif"),
          findsOneWidget,
        );
      }
    });
  }
  testWidgets('CO07 previous step preserves composition and search', (t) async {
    final h = Harness();
    await h.mount(t);
    await all(t);
    await drawComposition(t);
    final before = await assignment(t, h);
    final search = find.byType(TextField);
    await reveal(t, search);
    await t.enterText(search, 'Boris');
    await t.pumpAndSettle();
    await tap(t, find.text('Précédent'));
    await tap(t, find.text('Continuer'));
    expect(t.widget<TextField>(search).controller!.text, 'Boris');
    await tap(t, find.byTooltip('Effacer la recherche'));
    expect(await assignment(t, h), before);
  });
  testWidgets('CO07 nickname does not hide unassigned status', (t) async {
    final h = Harness();
    h.roster = [
      for (final p in h.roster)
        if (p.id == 'a') p.copyWith(nickname: 'Le capitaine') else p,
    ];
    await h.mount(t);
    await tap(
      t,
      find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.semanticsLabel == 'Marquer ${h.roster.first.name} présent',
      ),
    );
    expect(find.text('« Le capitaine »'), findsOneWidget);
    expect(find.text('Choisir A ou B'), findsOneWidget);
  });
  testWidgets('CO08 empty composition and touch targets are explicit', (
    t,
  ) async {
    final h = Harness();
    await h.mount(t);
    await reveal(t, find.byKey(const ValueKey('composition-overview')));
    expect(find.text('Tous les présents sont affectés'), findsNothing);
    final drawRect = t.getRect(find.byKey(const ValueKey('composition-draw')));
    final clearRect = t.getRect(
      find.byKey(const ValueKey('composition-clear')),
    );
    expect(
      (drawRect.center.dy - clearRect.center.dy).abs(),
      lessThan(1),
      reason: 'Les deux commandes tiennent côte à côte à393dp/100%.',
    );
    expect(
      t
          .widget<OutlinedButton>(
            find.byKey(const ValueKey('composition-draw')),
          )
          .onPressed,
      isNull,
    );
    final all = find.widgetWithText(TextButton, 'Tout cocher');
    await reveal(t, all);
    expect(t.getSize(all).height, greaterThanOrEqualTo(48));
    final present = find.ancestor(
      of: find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.semanticsLabel == 'Marquer ${h.roster.first.name} présent',
      ),
      matching: find.byType(TextButton),
    );
    await reveal(t, present);
    expect(t.getSize(present).height, greaterThanOrEqualTo(48));
  });
  testWidgets(
    'CO08 fifteen players recommendation keeps whole words at large text',
    (t) async {
      final h = Harness();
      final seed = h.roster.first;
      h.roster = [
        for (var i = 0; i < 15; i++)
          seed.copyWith(id: 'p$i', name: 'Joueur $i'),
      ];
      await h.mount(t, width: 320, scale: 2);
      await all(t);
      await reveal(t, find.text('15 joueurs présents'));
      final p = t.renderObject<RenderParagraph>(
        find.descendant(
          of: find.text('15 joueurs présents'),
          matching: find.byType(RichText),
        ),
      );
      expect(
        p.getBoxesForSelection(
          const TextSelection(baseOffset: 3, extentOffset: 10),
        ),
        hasLength(1),
      );
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('CO07 colors and names survive redraw and clear', (t) async {
    final h = Harness();
    await h.mount(t);
    await all(t);
    await drawComposition(t);
    final original = names();
    await tap(t, find.text('Couleurs des équipes'));
    await tap(t, find.byKey(const ValueKey('team-color-A-Orange')));
    final color = t
        .widget<TeamAppearanceEditor>(find.byType(TeamAppearanceEditor))
        .colors['A'];
    expect((await submit(t)).onPressed, isNull);
    await tap(t, find.text('Couleurs des équipes'));
    await drawComposition(t);
    await tap(t, find.byKey(const ValueKey('composition-clear')));
    await tap(t, find.widgetWithText(FilledButton, 'Effacer les affectations'));
    await tap(t, find.text('Couleurs des équipes'));
    expect(
      t
          .widget<TeamAppearanceEditor>(find.byType(TeamAppearanceEditor))
          .colors['A'],
      color,
    );
    await tap(t, find.byTooltip('Réinitialiser Équipe A'));
    await tap(t, find.text('Couleurs des équipes'));
    await drawComposition(t);
    expect((await submit(t)).onPressed, isNotNull);
    expect(names(), original);
  });
}
