import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/core/widgets/app_error_state.dart';
import 'package:statoo/features/ranking/application/ranking_providers.dart';
import 'package:statoo/features/ranking/domain/standing_entry.dart';
import 'package:statoo/features/ranking/presentation/standings_screen.dart';
import 'package:statoo/features/stats/application/stats_providers.dart';
import 'package:statoo/features/stats/domain/group_records.dart';
import 'package:statoo/features/stats/domain/group_stats.dart';
import 'package:statoo/features/stats/domain/group_totals.dart';
import 'package:statoo/features/stats/presentation/stats_screen.dart';
import 'package:statoo/features/team/application/team_provider.dart';

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets(
    'Lot 5 — StandingsScreen segmented switcher uses onPrimary contrast & >= 48dp height',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            standingsProvider.overrideWith(
              (ref) async => const <StandingEntry>[],
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const StandingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final segmentFinder = find.byKey(const Key('standings_mode_championship'));
      expect(segmentFinder, findsOneWidget);
      expect(tester.getSize(segmentFinder).height, greaterThanOrEqualTo(48));

      final text = tester.widget<Text>(
        find.descendant(of: segmentFinder, matching: find.text('Championnat')),
      );
      expect(text.style?.color, AppTheme.lightTheme.colorScheme.onPrimary);
    },
  );

  testWidgets(
    'Lot 5 — StatsScreen uses shared AppErrorState on provider failure',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            groupTotalsProvider.overrideWith(
              (ref) => Future<GroupTotals>.error(Exception('Stats DB error')),
            ),
            activeTeamIdProvider.overrideWith(() => ActiveTeamIdNotifier(initialValue:'qa')),
            groupStatsProvider.overrideWith((ref)=>Future<GroupStats>.error(Exception('Stats DB error'))),
            groupRecordsProvider.overrideWith(
              (ref) async => const <FunRecord>[],
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const StatsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppErrorState), findsOneWidget);
      expect(find.textContaining('Stats DB error'), findsNothing);
      expect(find.text('Réessayer'), findsOneWidget);
    },
  );
}
