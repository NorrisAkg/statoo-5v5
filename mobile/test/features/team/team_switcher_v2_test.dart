// Preserve Material imports for the pinned Flutter SDK.
// ignore_for_file: deprecated_member_use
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
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/shared/data/shared_service.dart';
import 'package:statoo/features/shared/domain/sync_status.dart';
import 'package:statoo/features/team/application/team_provider.dart';
import 'package:statoo/features/team/domain/team_info.dart';
import 'package:statoo/features/team/presentation/team_switcher_bottom_sheet.dart';

import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart';
import 'support/team_switcher_fixture.dart';

typedef Harness = ({
  ProviderContainer container,
  GoRouter router,
  SharedService service,
});

Future<Harness> mount(
  WidgetTester t, {
  SwitcherRepository? repo,
  double width = 393,
  double scale = 1,
  bool dark = false,
  SyncStatus status = SyncStatus.unverified,
  bool collective = false,
  bool expired = false,
  List<String> roles = const ['ADMIN'],
  bool settle = true,
}) async {
  t.view.physicalSize = Size(width, 1000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final repository = repo ?? SwitcherRepository();
  final service = SharedService(AppDatabase.instance)
    ..identity = {
      'group_id': switcherShared.id,
      'expires_at': expired ? '2000-01-01T00:00:00Z' : '2099-01-01T00:00:00Z',
      'account': {'id': 'qa', 'roles': roles, 'shared': collective},
    };
  service.protectedGroups.addAll([switcherShared.id, switcherThird.id]);
  addTearDown(service.dispose);
  final c = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      teamRepositoryProvider.overrideWithValue(repository),
      activeTeamIdProvider.overrideWith(
        () => ActiveTeamIdNotifier(initialValue: switcherShared.id),
      ),
      sharedServiceProvider.overrideWithValue(service),
      for (final id in [switcherShared.id, switcherLocal.id, switcherThird.id])
        sharedSyncStatusProvider(id).overrideWithValue(
          id == switcherShared.id
              ? status
              : id == switcherThird.id
              ? SyncStatus.reconnect
              : SyncStatus.local,
        ),
    ],
  );
  addTearDown(c.dispose);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showTeamSwitcher(context),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: '/creer-equipe',
        builder: (_, _) => const Scaffold(body: Text('Création')),
      ),
      GoRoute(
        path: '/groupe-partage',
        builder: (_, state) => Scaffold(
          body: Text('Connexion : ${state.uri.queryParameters['rejoindre']}'),
        ),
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
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: RepaintBoundary(
            key: const ValueKey('sport_capture'),
            child: child,
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
  await t.tap(find.text('Ouvrir'));
  if (settle) {
    await t.pumpAndSettle();
  } else {
    await t.pump(const Duration(milliseconds: 400));
  }
  return (container: c, router: router, service: service);
}

Future<void> reveal(WidgetTester t, Finder f, {bool settle = true}) async {
  await t.ensureVisible(f);
  if (settle) {
    await t.pumpAndSettle();
  } else {
    await t.pump(const Duration(milliseconds: 20));
  }
}

Finder tile(String text) =>
    find.ancestor(of: find.text(text), matching: find.byType(InkWell)).first;
void whole(WidgetTester t, String label, String word) {
  final finder = find.text(label);
  expect(finder, findsOneWidget);
  final paragraph = t.renderObject<RenderParagraph>(
    find.descendant(of: finder, matching: find.byType(RichText)),
  );
  final start = label.indexOf(word);
  expect(start, greaterThanOrEqualTo(0));
  expect(
    paragraph.getBoxesForSelection(
      TextSelection(baseOffset: start, extentOffset: start + word.length),
    ),
    hasLength(1),
    reason: 'Mot entier : $word',
  );
}

void main() {
  setUpAll(initializeV2Fonts);
  testWidgets('SWW01 identité réelle et compteurs isolés', (t) async {
    final repo = SwitcherRepository();
    await mount(t, repo: repo);
    expect(find.text('2 groupes'), findsOneWidget);
    expect(find.text('Le Five'), findsOneWidget);
    expect(find.text(switcherShared.name), findsOneWidget);
    expect(find.text('#12345678'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget);
    expect(find.text('À actualiser'), findsOneWidget);
    expect(find.text('5 joueurs · 2 séances'), findsOneWidget);
    await reveal(t, find.text('Futsal entreprise'));
    expect(find.text('Local sur cet appareil'), findsOneWidget);
    expect(find.text('1 joueur · 0 séance'), findsOneWidget);
    expect(repo.countsRead.toSet(), {switcherShared.id, switcherLocal.id});
  });
  for (final entry in {
    SyncStatus.unverified: 'À actualiser',
    SyncStatus.syncing: 'Synchronisation…',
    SyncStatus.pending: 'En attente',
    SyncStatus.review: 'À vérifier',
    SyncStatus.retry: 'À réessayer',
    SyncStatus.upToDate: 'À jour',
    SyncStatus.reconnect: 'À reconnecter',
  }.entries) {
    testWidgets('SWW02 état ${entry.key.name} du bon groupe', (t) async {
      await mount(t, status: entry.key);
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text('Local sur cet appareil'), findsOneWidget);
      if (entry.key != SyncStatus.upToDate) {
        expect(find.text('À jour'), findsNothing);
      }
    });
  }
  for (final kind in ['other', 'collective', 'expired', 'unknown']) {
    testWidgets('SWW03 aucun rôle inventé $kind', (t) async {
      final repo = SwitcherRepository();
      if (kind == 'other') repo.teams = [switcherThird];
      await mount(
        t,
        repo: repo,
        collective: kind == 'collective',
        expired: kind == 'expired',
        roles: kind == 'unknown' ? ['UNKNOWN'] : ['ADMIN'],
      );
      if (kind == 'collective') {
        expect(find.text('Accès collectif · Lecture seule'), findsOneWidget);
      } else if (kind == 'unknown') {
        expect(find.text('Rôle non renseigné'), findsOneWidget);
      } else {
        expect(find.text('Rôle à vérifier'), findsOneWidget);
      }
      expect(find.text('Admin'), findsNothing);
    });
  }
  testWidgets('SWW04 actif ferme sans écriture ni navigation parasite', (
    t,
  ) async {
    final repo = SwitcherRepository();
    final h = await mount(t, repo: repo);
    await t.tap(find.text('Le Five'));
    await t.pumpAndSettle();
    expect(find.byType(TeamSwitcherBottomSheet), findsNothing);
    expect(repo.writes, isEmpty);
    expect(h.router.routeInformationProvider.value.uri.path, '/');
  });
  testWidgets(
    'SWW05 double bascule verrouillée, progression et succès unique',
    (t) async {
      final repo = SwitcherRepository()..writeGate = Completer<void>();
      final h = await mount(t, repo: repo);
      await reveal(t, tile(switcherLocal.name));
      final action = t.widget<InkWell>(tile(switcherLocal.name)).onTap!;
      action();
      action();
      await t.pump();
      expect(repo.writes, [switcherLocal.id]);
      expect(h.container.read(activeTeamIdProvider), switcherShared.id);
      expect(find.text('Changement de groupe…'), findsOneWidget);
      expect(
        t.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed,
        isNull,
      );
      repo.writeGate!.complete();
      await t.pumpAndSettle();
      expect(h.container.read(activeTeamIdProvider), switcherLocal.id);
      expect(find.byType(TeamSwitcherBottomSheet), findsNothing);
      expect(find.text('Groupe actif : ${switcherLocal.name}'), findsOneWidget);
      expect(t.takeException(), isNull);
    },
  );
  for (final failure in ['read', 'write', 'missing']) {
    testWidgets('SWW06 bascule erreur $failure récupérable sans faux succès', (
      t,
    ) async {
      final repo = SwitcherRepository();
      final h = await mount(t, repo: repo);
      repo
        ..failRead = failure == 'read'
        ..failWrite = failure == 'write';
      if (failure == 'missing') repo.teams.remove(switcherLocal);
      await reveal(t, tile(switcherLocal.name));
      await t.tap(find.text(switcherLocal.name));
      await t.pumpAndSettle();
      expect(find.byType(TeamSwitcherBottomSheet), findsOneWidget);
      expect(h.container.read(activeTeamIdProvider), switcherShared.id);
      expect(
        find.text('Impossible de changer de groupe. Réessayez.'),
        findsOneWidget,
      );
      expect(find.textContaining('PRIVATE'), findsNothing);
      repo
        ..failRead = false
        ..failWrite = false;
      if (failure == 'missing') repo.teams.add(switcherLocal);
      await reveal(t, tile(switcherLocal.name));
      await t.tap(find.text(switcherLocal.name));
      await t.pumpAndSettle();
      expect(h.container.read(activeTeamIdProvider), switcherLocal.id);
    });
  }
  testWidgets(
    'SWW07 feuille fermée pendant bascule : aucune route dépilée ensuite',
    (t) async {
      final repo = SwitcherRepository()..writeGate = Completer<void>();
      final h = await mount(t, repo: repo);
      await reveal(t, tile(switcherLocal.name));
      await t.tap(find.text(switcherLocal.name));
      await t.pump();
      h.router.pop();
      await t.pumpAndSettle();
      repo.writeGate!.complete();
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('Ouvrir'), findsOneWidget);
      expect(h.router.routeInformationProvider.value.uri.path, '/');
    },
  );
  for (final state in ['empty', 'loading', 'error']) {
    testWidgets('SWW08 liste $state et actions disponibles', (t) async {
      final repo = SwitcherRepository();
      if (state == 'empty') repo.teams = [];
      if (state == 'loading') repo.listGate = Completer();
      if (state == 'error') repo.failList = true;
      await mount(t, repo: repo, settle: state != 'loading');
      expect(find.text('Créer un nouveau groupe'), findsOneWidget);
      expect(find.text('Rejoindre un groupe'), findsOneWidget);
      if (state == 'empty') {
        expect(find.text('Aucun groupe configuré'), findsOneWidget);
      }
      if (state == 'error') {
        expect(find.textContaining('PRIVATE'), findsNothing);
        repo.failList = false;
        await t.tap(find.text('Réessayer'));
        await t.pumpAndSettle();
        expect(find.text('Le Five'), findsOneWidget);
      }
    });
  }
  testWidgets('SWW09 compteurs en erreur ne sont pas zéro', (t) async {
    await mount(t, repo: SwitcherRepository()..failCounts = true);
    expect(find.text('Effectif indisponible'), findsWidgets);
    expect(find.text('0 joueurs · 0 séance'), findsNothing);
  });
  for (final create in [true, false]) {
    testWidgets('SWW10 navigation unique create=$create', (t) async {
      final h = await mount(t);
      final finder = create
          ? find.byType(PrimaryButton)
          : find.widgetWithText(OutlinedButton, 'Rejoindre un groupe');
      await reveal(t, finder);
      final action = create
          ? t.widget<PrimaryButton>(finder).onPressed!
          : t.widget<OutlinedButton>(finder).onPressed!;
      action();
      action();
      await t.pumpAndSettle();
      expect(find.text(create ? 'Création' : 'Connexion : 1'), findsOneWidget);
      expect(find.byType(TeamSwitcherBottomSheet), findsNothing);
      expect(t.takeException(), isNull);
      h.router.pop();
      await t.pumpAndSettle();
      expect(find.text('Ouvrir'), findsOneWidget);
    });
  }
  for (final dark in [false, true]) {
    testWidgets('SWW12 erreur lisible à 320/200 dark=$dark', (t) async {
      final repo = SwitcherRepository()..failList = true;
      await mount(t, repo: repo, width: 320, scale: 2, dark: dark);
      await reveal(t, find.text('Réessayer'));
      whole(t, 'Réessayer', 'Réessayer');
      await captureSport(t, 'erreur-320-2.0-${dark ? 'sombre' : 'clair'}');
      repo.failList = false;
      await t.tap(find.text('Réessayer'));
      await t.pumpAndSettle();
      expect(find.text('Le Five'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
  for (final width in [320.0, 393.0, 1440.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final dark in [false, true]) {
        testWidgets('SWW11 cadrage $width $scale $dark', (t) async {
          final repo = SwitcherRepository()
            ..teams = [
              const TeamInfo(
                id: '12345678',
                name:
                    'Association sportive du mercredi à Saint-Germain-en-Laye',
                shortName: 'Le Five',
                location: 'Terrain municipal de Saint-Germain-en-Laye',
              ),
              switcherLocal,
            ];
          await mount(
            t,
            repo: repo,
            width: width,
            scale: scale,
            dark: dark,
            roles: ['ADMIN', 'SGA'],
          );
          expect(
            t.getSize(find.byType(TeamSwitcherBottomSheet)).width,
            lessThanOrEqualTo(640),
          );
          whole(t, 'Vos groupes', 'groupes');
          await captureSport(
            t,
            'ouverture-${width.toInt()}-$scale-${dark ? 'sombre' : 'clair'}',
          );
          await reveal(t, find.text('Le Five'));
          whole(t, 'Le Five', 'Five');
          whole(t, '#12345678', '#12345678');
          final name = '${width.toInt()}-$scale-${dark ? 'sombre' : 'clair'}';
          await captureSport(t, 'groupes-$name');
          await reveal(t, find.text('Rejoindre un groupe'));
          whole(t, 'Rejoindre un groupe', 'Rejoindre');
          whole(t, 'Créer un nouveau groupe', 'nouveau');
          expect(
            t
                .getSize(
                  find.widgetWithText(OutlinedButton, 'Rejoindre un groupe'),
                )
                .height,
            greaterThanOrEqualTo(48),
          );
          await captureSport(t, 'actions-$name');
          expect(t.takeException(), isNull);
        });
      }
    }
  }
}
