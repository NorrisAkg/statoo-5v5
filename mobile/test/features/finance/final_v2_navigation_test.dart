import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/finance/application/finance_providers.dart';
import 'package:statoo/features/finance/domain/financial_defaults.dart';
import 'package:statoo/features/finance/presentation/financial_point_screen.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/team/application/team_provider.dart';

import '../../support/v2_layout_fixtures.dart';
import 'financial_point_compact_test.dart' as fixture;

void main() {
  setUpAll(initializeV2Fonts);
  Future<GoRouter> mount(
    WidgetTester t,
    fixture.Ledger repo, {
    bool nested = false,
  }) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final router = GoRouter(
      initialLocation: nested ? '/previous' : '/point',
      routes: [
        GoRoute(
          path: '/point',
          builder: (_, _) => const FinancialPointScreen(sessionId: 's'),
        ),
        GoRoute(
          path: '/seances',
          builder: (_, _) => const Scaffold(body: Text('Historique QA')),
        ),
        GoRoute(
          path: '/previous',
          builder: (_, _) => const Scaffold(body: Text('Précédent QA')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          activeTeamIdProvider.overrideWith(
            () => ActiveTeamIdNotifier(initialValue: 'g'),
          ),
          sharedServiceProvider.overrideWithValue(repo.shared),
          financeRepositoryProvider.overrideWithValue(repo),
          playersListProvider.overrideWith(() => fixture.Members(false)),
          sessionDetailProvider(
            's',
          ).overrideWith((_) async => Session(id: 's', playedAt: fixture.date)),
          sessionParticipantsProvider('s').overrideWith((_) async => []),
          financialDefaultsProvider.overrideWith(
            (_) async => const FinancialDefaults(),
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          locale: const Locale('fr'),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          supportedLocales: const [Locale('fr')],
          routerConfig: router,
        ),
      ),
    );
    if (nested) unawaited(router.push('/point'));
    if (repo.loadGate == null) {
      await t.pumpAndSettle();
    } else {
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
    }
    return router;
  }

  Future<void> back(WidgetTester t) async {
    await t.tap(find.byTooltip('Retour'));
    await t.pumpAndSettle();
  }

  for (final nested in [false, true]) {
    testWidgets('RF_NAV clean nested=$nested returns to expected destination', (
      t,
    ) async {
      await mount(t, fixture.Ledger(), nested: nested);
      expect(find.byTooltip('Retour'), findsOneWidget);
      await back(t);
      expect(
        find.text(nested ? 'Précédent QA' : 'Historique QA'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    });
  }
  for (final mode in ['double', 'disposed', 'covered']) {
    testWidgets(
      'RF_NAV stale or double back callback $mode cannot redirect another page',
      (t) async {
        final router = await mount(t, fixture.Ledger(), nested: true);
        final callback = t
            .widget<BackButton>(find.byType(BackButton))
            .onPressed!;
        if (mode == 'double') {
          callback();
          callback();
        } else if (mode == 'disposed') {
          callback();
          await t.pumpAndSettle();
          callback();
        } else {
          unawaited(router.push('/seances'));
          await t.pumpAndSettle();
          callback();
        }
        await t.pumpAndSettle();
        expect(
          find.text(mode == 'covered' ? 'Historique QA' : 'Précédent QA'),
          findsOneWidget,
        );
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets('RF_NAV covered deferred discard can be retried after return', (
    t,
  ) async {
    final router = await mount(t, fixture.Ledger());
    final details = find.byKey(const Key('fp_details_a'));
    await t.scrollUntilVisible(
      details.hitTestable(),
      150,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await t.tap(details);
    await t.pumpAndSettle();
    final amount = find.descendant(
      of: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Cotisation de Alice',
      ),
      matching: find.byType(TextField),
    );
    await t.enterText(amount, '75');
    await t.pump();
    await back(t);
    await t.tap(find.text('Abandonner les modifications'));
    unawaited(router.push('/seances'));
    await t.pumpAndSettle();
    expect(find.text('Historique QA'), findsOneWidget);
    router.pop();
    await t.pumpAndSettle();
    await back(t);
    expect(find.text('Quitter sans enregistrer ?'), findsOneWidget);
    await t.tap(find.text('Continuer la saisie'));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(amount).controller!.text, '75');
    expect(t.takeException(), isNull);
  });
  for (final discard in [false, true]) {
    testWidgets('RF_NAV cold dirty discard=$discard preserves confirmation', (
      t,
    ) async {
      final repo = fixture.Ledger();
      await mount(t, repo);
      final details = find.byKey(const Key('fp_details_a'));
      await t.scrollUntilVisible(
        details.hitTestable(),
        150,
        scrollable: find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await t.tap(details);
      await t.pumpAndSettle();
      final amount = find.descendant(
        of: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Cotisation de Alice',
        ),
        matching: find.byType(TextField),
      );
      await t.enterText(amount, '75');
      await t.pump();
      await back(t);
      expect(find.text('Quitter sans enregistrer ?'), findsOneWidget);
      await t.tap(
        find.text(
          discard ? 'Abandonner les modifications' : 'Continuer la saisie',
        ),
      );
      await t.pumpAndSettle();
      expect(
        find.text('Historique QA'),
        discard ? findsOneWidget : findsNothing,
      );
      if (!discard) expect(t.widget<TextField>(amount).controller!.text, '75');
      expect(repo.saves, 0);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('RF_NAV cold search is not an unsaved financial mutation', (
    t,
  ) async {
    await mount(t, fixture.Ledger());
    await t.enterText(find.byType(TextField).first, 'Alice');
    await t.pump();
    await back(t);
    expect(find.text('Historique QA'), findsOneWidget);
    expect(find.text('Quitter sans enregistrer ?'), findsNothing);
  });
  testWidgets(
    'RF_NAV cold pending save cannot be left by the new back action',
    (t) async {
      final repo = fixture.Ledger()..gate = Completer<void>();
      await mount(t, repo);
      final validate = find.text('Valider le point');
      await t.ensureVisible(validate);
      await t.tap(validate);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).last, 'Correction QA');
      await t.tap(find.text('Confirmer'));
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(find.byTooltip('Retour'));
      await t.pump(const Duration(milliseconds: 400));
      expect(find.byType(FinancialPointScreen), findsOneWidget);
      expect(find.text('Historique QA'), findsNothing);
      repo.gate!.complete();
      await t.pumpAndSettle();
      await back(t);
      expect(find.text('Historique QA'), findsOneWidget);
      expect(repo.saves, 1);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('RF_NAV cold loading has an exit without writes', (t) async {
    final repo = fixture.Ledger()..loadGate = Completer<void>();
    await mount(t, repo);
    expect(find.byTooltip('Retour'), findsOneWidget);
    await back(t);
    expect(find.text('Historique QA'), findsOneWidget);
    repo.loadGate!.complete();
    await t.pumpAndSettle();
    expect(repo.saves, 0);
    expect(t.takeException(), isNull);
  });
  testWidgets('RF_NAV cold failed load has an exit without writes', (t) async {
    final repo = fixture.Ledger()..loadError = true;
    await mount(t, repo);
    await back(t);
    expect(find.text('Historique QA'), findsOneWidget);
    expect(repo.saves, 0);
    expect(t.takeException(), isNull);
  });
}
