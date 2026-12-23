// Project targets Flutter 3.47; retain its Material imports with SDK 3.50.
// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/core/router/app_router.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/core/widgets/primary_button.dart';
import 'package:statoo/features/onboarding/application/onboarding_provider.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/shared/data/shared_service.dart';
import 'package:statoo/features/shared/domain/sync_status.dart';
import 'package:statoo/features/shared/presentation/readonly_invite_section.dart';
import 'package:statoo/features/shared/presentation/shared_group_identity_card.dart';
import 'package:statoo/features/shared/presentation/shared_group_screen.dart';
import 'package:statoo/features/team/application/team_provider.dart';
import 'package:statoo/features/team/domain/team_info.dart';
import 'package:statoo/features/team/presentation/team_switcher_bottom_sheet.dart';

import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart';

SharedService service({
  List<String> roles = const ['MEMBER'],
  bool shared = false,
}) => SharedService(AppDatabase.instance)
  ..baseUrl = 'https://example.test'
  ..identity = {
    'group_id': '#13120987',
    'expires_at': DateTime.now().add(const Duration(days: 1)).toIso8601String(),
    'account': {
      'id': 'me',
      'username': 'admin.norris',
      'roles': roles,
      'shared': shared,
    },
  }
  ..snapshot = {
    'name': 'Five du mercredi — Les amis du quartier',
    'accounts': <dynamic>[],
    'documents': <String, dynamic>{},
  };

class _Team extends TeamInfoNotifier {
  @override
  Future<TeamInfo?> build() async => const TeamInfo(id: 'g', name: 'Les amis');
}

const Map<SyncStatus, String> labels = {
  SyncStatus.local: 'Local',
  SyncStatus.reconnect: 'À reconnecter',
  SyncStatus.unverified: 'À actualiser',
  SyncStatus.syncing: 'Synchronisation…',
  SyncStatus.pending: 'En attente',
  SyncStatus.review: 'À vérifier',
  SyncStatus.retry: 'À réessayer',
  SyncStatus.upToDate: 'À jour',
};

Future<ProviderContainer> mount(
  WidgetTester t,
  SharedService s, {
  double width = 393,
  double scale = 1,
  bool dark = false,
  SyncStatus? status = SyncStatus.unverified,
}) async {
  t.view.physicalSize = Size(width, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final c = ProviderContainer(
    overrides: [
      sharedServiceProvider.overrideWithValue(s),
      if (status != null)
        sharedSyncStatusProvider(s.groupId).overrideWithValue(status),
    ],
  );
  addTearDown(c.dispose);
  addTearDown(s.dispose);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: RepaintBoundary(
            key: const ValueKey('sport_capture'),
            child: child,
          ),
        ),
        home: const SharedGroupScreen(),
      ),
    ),
  );
  await t.pumpAndSettle();
  return c;
}

Future<void> reveal(WidgetTester t, Finder f) async {
  for (var i = 0; i < 35 && f.hitTestable().evaluate().isEmpty; i++) {
    await t.drag(find.byType(ListView).first, const Offset(0, -180));
    await t.pumpAndSettle();
  }
  expect(f.hitTestable(), findsOneWidget);
}

void main() {
  setUpAll(initializeV2Fonts);
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });
  testWidgets('V2 statut réactif à expiration sans changer le groupe affiché', (
    t,
  ) async {
    final s = service();
    final c = await mount(t, s, status: null);
    expect(find.text('À actualiser'), findsOneWidget);
    s.identity!['expires_at'] = DateTime(2000).toIso8601String();
    c.read(sharedStatusProvider.notifier).refresh();
    await t.pumpAndSettle();
    expect(find.text('À reconnecter'), findsOneWidget);
    expect(find.text('À jour'), findsNothing);
  });
  testWidgets('V2 invitation expirée désactivée et explicite', (t) async {
    final s = service(roles: ['ADMIN']);
    s.identity!['expires_at'] = DateTime(2000).toIso8601String();
    await mount(t, s, status: SyncStatus.reconnect);
    await reveal(t, find.text('Gérer l’invitation'));
    final button = t.widget<OutlinedButton>(
      find.ancestor(
        of: find.text('Gérer l’invitation'),
        matching: find.byType(OutlinedButton),
      ),
    );
    expect(button.onPressed, isNull);
    expect(
      find.text('Reconnectez-vous pour gérer les invitations.'),
      findsOneWidget,
    );
  });
  testWidgets(
    'V2 dialogue ouvert : retrait du rôle masque immédiatement les commandes',
    (t) async {
      final s = service(roles: ['ADMIN']);
      final c = await mount(t, s);
      await reveal(t, find.text('Gérer l’invitation'));
      await t.tap(find.text('Gérer l’invitation'));
      await t.pumpAndSettle();
      expect(find.text('Activer et générer un code'), findsOneWidget);
      (s.identity!['account'] as Map)['roles'] = ['MEMBER'];
      c.read(sharedStatusProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(find.text('Activer et générer un code'), findsNothing);
    },
  );
  testWidgets('V2 boutons principaux conservent Poppins à grand texte', (
    t,
  ) async {
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: PrimaryButton(
            label: 'Synchroniser maintenant',
            onPressed: () {},
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final paragraph = t.renderObject<RenderParagraph>(
      find.text('Synchroniser maintenant'),
    );
    expect(
      (paragraph.text as TextSpan).style?.fontFamily,
      startsWith('Poppins'),
    );
  });
  for (final e in labels.entries) {
    testWidgets('V2 état réel ${e.key.name}', (t) async {
      await mount(t, service(), status: e.key);
      expect(find.text(e.value), findsOneWidget);
      if (e.key != SyncStatus.upToDate) {
        expect(find.text('À jour'), findsNothing);
      }
      expect(find.text('admin.norris'), findsOneWidget);
      expect(find.text('Membre'), findsOneWidget);
    });
  }
  testWidgets(
    'V2 copie uniquement ID avec confirmation après le presse-papiers',
    (t) async {
      final gate = Completer<void>();
      String? copied;
      var calls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              calls++;
              copied = (call.arguments as Map)['text'] as String;
              await gate.future;
            }
            return null;
          });
      await mount(t, service());
      final button = find.text('Copier l’ID');
      await t.tap(button);
      await t.pump();
      await t.tap(button);
      await t.pump();
      expect(calls, 1);
      expect(copied, '#13120987');
      expect(find.text('Identifiant copié'), findsNothing);
      gate.complete();
      await t.pumpAndSettle();
      expect(find.text('Identifiant copié'), findsOneWidget);
    },
  );
  testWidgets('V2 refus presse-papiers affiché sans faux succès', (t) async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            throw PlatformException(code: 'denied', message: 'SECRET');
          }
          return null;
        });
    await mount(t, service());
    await t.tap(find.text('Copier l’ID'));
    await t.pumpAndSettle();
    expect(
      find.text('Impossible de copier l’identifiant. Réessayez.'),
      findsOneWidget,
    );
    expect(find.text('Identifiant copié'), findsNothing);
    expect(find.textContaining('SECRET'), findsNothing);
    expect(t.takeException(), isNull);
  });
  for (final change in [
    'group',
    'account',
    'server',
    'logout',
    'unmount',
    'group-inplace',
    'account-inplace',
    'token',
  ]) {
    testWidgets('V2 copie différée : contexte $change invalide le succès', (
      t,
    ) async {
      final gate = Completer<void>();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') await gate.future;
            return null;
          });
      final s = service();
      final c = await mount(t, s);
      await t.tap(find.text('Copier l’ID'));
      await t.pump();
      switch (change) {
        case 'group-inplace':
          s.identity!['group_id'] = 'other';
        case 'account-inplace':
          (s.identity!['account'] as Map)['id'] = 'other';
        case 'token':
          s.token = 'other';
        case 'group':
          s.identity = {...s.identity!, 'group_id': 'other'};
        case 'account':
          s.identity = {
            ...s.identity!,
            'account': {'id': 'other', 'roles': <String>[]},
          };
        case 'server':
          s.baseUrl = 'https://other.test';
        case 'logout':
          s.identity = null;
        case 'unmount':
          await t.pumpWidget(const SizedBox());
      }
      if (change != 'unmount') c.read(sharedStatusProvider.notifier).refresh();
      gate.complete();
      await t.pumpAndSettle();
      expect(find.text('Identifiant copié'), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
      c.dispose();
      await t.pump();
    });
  }
  for (final roles in [
    <String>['ADMIN'],
    <String>['TR'],
    <String>['PDT'],
    <String>['MEMBER'],
    <String>[],
  ]) {
    for (final shared in [false, true]) {
      testWidgets(
        'V2 invitation visible uniquement admin individuel $roles collectif=$shared',
        (t) async {
          await mount(t, service(roles: roles, shared: shared));
          final eligible = roles.contains('ADMIN') && !shared;
          expect(
            find.text('Invitation rapide · Lecture seule'),
            eligible ? findsOneWidget : findsNothing,
          );
          if (shared) {
            expect(
              find.text('Accès collectif · Lecture seule'),
              findsOneWidget,
            );
          }
          if (eligible) {
            await reveal(t, find.text('Gérer l’invitation'));
            await t.tap(find.text('Gérer l’invitation'));
            await t.pumpAndSettle();
            expect(find.byType(ReadonlyInviteSection), findsOneWidget);
            expect(find.text('Activer et générer un code'), findsOneWidget);
          }
        },
      );
    }
  }
  for (final width in [320.0, 393.0, 1440.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final dark in [false, true]) {
        testWidgets('V2 identité cadrée $width $scale sombre=$dark', (t) async {
          await mount(
            t,
            service(roles: ['ADMIN', 'SGA']),
            width: width,
            scale: scale,
            dark: dark,
          );
          expect(t.takeException(), isNull);
          expect(
            t.getSize(find.byType(SharedGroupIdentityCard)).width,
            lessThanOrEqualTo(728),
          );
          await captureSport(
            t,
            'groupe-${width.toInt()}-$scale-${dark ? 'sombre' : 'clair'}',
          );
          await reveal(t, find.text('Copier l’ID'));
          await t.tap(find.text('Copier l’ID'));
          await t.pumpAndSettle();
          expect(find.text('Identifiant copié'), findsOneWidget);
          await reveal(t, find.text('Gérer l’invitation'));
          await captureSport(
            t,
            'invitation-${width.toInt()}-$scale-${dark ? 'sombre' : 'clair'}',
          );
          await t.tap(find.text('Gérer l’invitation'));
          await t.pumpAndSettle();
          await captureSport(
            t,
            'dialogue-${width.toInt()}-$scale-${dark ? 'sombre' : 'clair'}',
          );
          expect(t.takeException(), isNull);
        });
      }
    }
  }
  final List<({String state, double width, double scale, bool dark})>
  switcherCases = [
    for (final width in [320.0, 393.0, 1440.0])
      for (final scale in [1.0, 1.3, 2.0])
        for (final dark in [false, true])
          (state: 'data', width: width, scale: scale, dark: dark),
    for (final state in ['empty', 'loading', 'error'])
      (state: state, width: 320.0, scale: 2.0, dark: false),
  ];
  for (final config in switcherCases) {
    final state = config.state;
    final width = config.width;
    final scale = config.scale;
    final dark = config.dark;
    testWidgets(
      'V2 sélecteur rejoindre et créer accessibles $state $width $scale sombre=$dark',
      (t) async {
        t.view.physicalSize = Size(width, 640);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        final loading = Completer<List<TeamInfo>>();
        final c = ProviderContainer(
          retry: (_, _) => null,
          overrides: [
            allTeamsProvider.overrideWith(
              (ref) => switch (state) {
                'empty' => Future.value(<TeamInfo>[]),
                'loading' => loading.future,
                'error' => Future<List<TeamInfo>>.error(StateError('SECRET')),
                _ => Future.value([
                  const TeamInfo(
                    id: 'g',
                    name: 'Les amis du quartier très long',
                  ),
                ]),
              },
            ),
            activeTeamProvider.overrideWith(_Team.new),
            teamCountsProvider('g')
                .overrideWith((ref) async => {'players': 12, 'sessions': 3}),
          ],
        );
        addTearDown(c.dispose);
        String? destination;
        final r = GoRouter(
          routes: [
            GoRoute(
              path: '/',
              builder: (context, state) => Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showTeamSwitcher(context),
                    child: const Text('Ouvrir'),
                  ),
                ),
              ),
            ),
            GoRoute(
              path: '/groupe-partage',
              builder: (context, state) {
                destination = state.uri.toString();
                return const Scaffold(body: Text('Formulaire'));
              },
            ),
            GoRoute(
              path: '/creer-equipe',
              builder: (context, state) => const Scaffold(body: Text('Créer')),
            ),
          ],
        );
        addTearDown(r.dispose);
        await t.pumpWidget(
          UncontrolledProviderScope(
            container: c,
            child: MaterialApp.router(
              routerConfig: r,
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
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
        await t.tap(find.text('Ouvrir'));
        await t.pump();
        await t.pump(const Duration(seconds: 1));
        await t.pump();
        expect(t.takeException(), isNull);
        final join = find.text('Rejoindre un groupe');
        for (var i = 0; i < 15 && join.hitTestable().evaluate().isEmpty; i++) {
          await t.drag(
            find.byType(SingleChildScrollView).first,
            const Offset(0, -180),
          );
          await t.pump();
        }
        expect(join.hitTestable(), findsOneWidget);
        expect(find.textContaining('SECRET'), findsNothing);
        await captureSport(
          t,
          'selecteur-$state-${width.toInt()}-$scale-${dark ? 'sombre' : 'clair'}',
        );
        await t.tap(join);
        await t.pump(const Duration(seconds: 1));
        await t.pump();
        expect(destination, '/groupe-partage?rejoindre=1');
        expect(t.takeException(), isNull);
        if (!loading.isCompleted) loading.complete([]);
      },
    );
  }
  testWidgets(
    'V2 URL rejoindre affiche le formulaire sans déconnecter le groupe existant',
    (t) async {
      final s = service();
      final c = ProviderContainer(
        overrides: [
          sharedServiceProvider.overrideWithValue(s),
          hasSeenOnboardingProvider.overrideWith(
            () => OnboardingNotifier(initialValue: true),
          ),
          hasTeamProvider.overrideWith(
            () => HasTeamNotifier(initialValue: true),
          ),
        ],
      );
      addTearDown(c.dispose);
      addTearDown(s.dispose);
      final subscription = c.listen(appRouterProvider, (_, _) {});
      addTearDown(subscription.close);
      final router = c.read(appRouterProvider);
      await t.pumpWidget(
        UncontrolledProviderScope(
          container: c,
          child: MaterialApp.router(
            routerConfig: router,
            theme: AppTheme.lightTheme,
          ),
        ),
      );
      router.go('/groupe-partage?rejoindre=1');
      await t.pumpAndSettle();
      expect(find.text('Votre groupe, ensemble'), findsOneWidget);
      await reveal(t, find.text('Se connecter'));
      expect(find.text('Se connecter'), findsOneWidget);
      expect(s.groupId, '#13120987');
      expect(s.connected, isTrue);
      router.go('/groupe-partage');
      await t.pumpAndSettle();
      expect(find.text('Votre groupe, ensemble'), findsNothing);
      expect(find.byType(SharedGroupIdentityCard), findsOneWidget);
      router.go('/groupe-partage?rejoindre=1');
      await t.pumpAndSettle();
      expect(find.text('Votre groupe, ensemble'), findsOneWidget);
      expect(s.groupId, '#13120987');
      await t.pumpWidget(const SizedBox.shrink());
      c.dispose();
      await t.pump();
    },
  );
}
