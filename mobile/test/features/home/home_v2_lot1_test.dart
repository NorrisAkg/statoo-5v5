import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/core/widgets/app_error_state.dart';
import 'package:statoo/features/home/presentation/home_screen.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/players/domain/player.dart';
import 'package:statoo/features/ranking/application/ranking_providers.dart';
import 'package:statoo/features/ranking/domain/standing_entry.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';
import 'package:statoo/features/stats/application/stats_providers.dart';
import 'package:statoo/features/stats/domain/group_totals.dart';

class _StubPlayersNotifier extends PlayersNotifier {
  @override
  Future<List<Player>> build() async => const <Player>[];
}

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('fr_FR');
  });

  const stubTotals = GroupTotals(
    totalSessions: 7,
    rankedSessions: 7,
    friendlySessions: 0,
    totalPlayers: 14,
    activePlayers: 14,
    totalGoals: 42,
    avgGoalsPerSession: 6,
    totalAssists: 28,
    totalYellowCards: 3,
    totalRedCards: 0,
    totalPlayerGoals: 42,
    unassignedGoalsDifference: 0,
  );

  testWidgets(
    'Lot 1 — HomeScreen shows AppErrorState (not empty state) when standingsProvider fails (UI-005)',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            playersListProvider.overrideWith(_StubPlayersNotifier.new),
            sessionsListProvider.overrideWith(
              (ref) async => const <SessionSummaryItem>[],
            ),
            groupTotalsProvider.overrideWith((ref) async => stubTotals),
            standingsProvider.overrideWith(
              (ref) => Future<List<StandingEntry>>.error(
                Exception('SQLite locked'),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppErrorState), findsOneWidget);
      expect(find.text('Le classement est vide'), findsNothing);
      expect(find.text('Réessayer'), findsOneWidget);
    },
  );

  testWidgets(
    'Lot 1 — HomeScreen renders Bento quick-access cards for Finances & Groupe partagé',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            playersListProvider.overrideWith(_StubPlayersNotifier.new),
            sessionsListProvider.overrideWith(
              (ref) async => const <SessionSummaryItem>[],
            ),
            groupTotalsProvider.overrideWith((ref) async => stubTotals),
            standingsProvider.overrideWith(
              (ref) async => const <StandingEntry>[],
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView), const Offset(0, -450));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('home_bento_finances_tile')), findsOneWidget);
      expect(find.byKey(const Key('home_bento_shared_tile')), findsOneWidget);
      expect(find.text('Finances du groupe'), findsOneWidget);
      expect(find.text('Groupe partagé'), findsOneWidget);
    },
  );

  for (final dark in [false, true]) {
    testWidgets(
      'Lot 1 — HomeScreen renders cleanly at 320dp with 1.3x text scale (dark=$dark)',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              playersListProvider.overrideWith(_StubPlayersNotifier.new),
              sessionsListProvider.overrideWith(
                (ref) async => const <SessionSummaryItem>[],
              ),
              groupTotalsProvider.overrideWith((ref) async => stubTotals),
              standingsProvider.overrideWith(
                (ref) async => const <StandingEntry>[],
              ),
            ],
            child: MaterialApp(
              theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: const TextScaler.linear(1.3),
                ),
                child: child!,
              ),
              home: const HomeScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );
  }
}
