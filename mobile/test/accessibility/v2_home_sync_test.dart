// QA-only widget harness. No production repositories, network, or application edits.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/finance/application/finance_providers.dart';
import 'package:statoo/features/finance/domain/financial_report.dart';
import 'package:statoo/features/home/presentation/home_screen.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/ranking/application/ranking_providers.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/shared/data/shared_service.dart';
import 'package:statoo/features/stats/application/stats_providers.dart';
import 'package:statoo/features/team/application/team_provider.dart';

import '../support/v2_layout_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initializeV2Fonts);

  for (final scenario in [
    'local',
    'protected',
    'expired',
    'unverified',
    'warning',
  ])
    for (final dark in [false, true]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('SY home $scenario dark=$dark scale=$scale', (
          tester,
        ) async {
          tester.view.physicalSize = const Size(320, 852);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final service = SharedService(AppDatabase.instance);
          addTearDown(service.dispose);
          if (scenario != 'local') service.protectedGroups.add('qa');
          if (['expired', 'unverified', 'warning'].contains(scenario)) {
            service.identity = {
              'group_id': 'qa',
              'expires_at': scenario == 'expired'
                  ? '2000-01-01T00:00:00Z'
                  : '2099-01-01T00:00:00Z',
              'account': {
                'id': 'a',
                'roles': ['ADMIN'],
              },
            };
          }
          if (scenario == 'warning') {
            service.syncWarning = 'Transport unavailable';
          }
          final expected = switch (scenario) {
            'local' => 'Local',
            'protected' || 'expired' => 'À reconnecter',
            'warning' => 'À réessayer',
            _ => 'À actualiser',
          };
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                financialReportProvider.overrideWith(
                  (ref) async => FinancialReport(
                    asOf: DateTime(2026),
                    cash: 0,
                    members: const {},
                  ),
                ),
                sharedServiceProvider.overrideWithValue(service),
                activeTeamIdProvider.overrideWith(
                  () => ActiveTeamIdNotifier(initialValue: 'qa'),
                ),
                teamInfoProvider.overrideWith(V2Team.new),
                playersListProvider.overrideWith(V2Players.new),
                standingsProvider.overrideWith((ref) async => []),
                activeDraftSessionProvider.overrideWith((ref) async => null),
                allSessionsProvider.overrideWith((ref) async => []),
                groupTotalsProvider.overrideWith((ref) async => totals),
              ],
              child: MaterialApp(
                theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: const HomeScreen(),
              ),
            ),
          );
          await tester.runAsync(GoogleFonts.pendingFonts);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text(expected), findsOneWidget);
          expect(find.text('À jour'), findsNothing);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        });
      }
    }
}
