import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/core/widgets/app_error_state.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';
import 'package:statoo/features/sessions/presentation/sessions_screen.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/team/application/team_provider.dart';

void main() {
  setUpAll(() async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await initializeDateFormatting('fr_FR');
  });

  testWidgets(
    'Lot 3 — SessionsScreen shows AppErrorState (not raw error text) when sessionsListProvider fails',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activeTeamIdProvider.overrideWith(
              () => ActiveTeamIdNotifier(initialValue: 'qa'),
            ),
            historyFinancialStatusProvider.overrideWith((ref) async => {}),
            sessionsListProvider.overrideWith(
              (ref) => Future<List<SessionSummaryItem>>.error(
                Exception('DB failure'),
              ),
            ),
            allSessionsProvider.overrideWith(
              (ref) async => const <SessionSummaryItem>[],
            ),
            canWriteProvider('sport').overrideWithValue(true),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const SessionsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppErrorState), findsOneWidget);
      expect(find.textContaining('DB failure'), findsNothing);
      expect(find.text('Réessayer'), findsOneWidget);
    },
  );

  testWidgets(
    'Lot 3 — SessionsScreen filter chips have >= 48dp accessible touch height (UI-010)',
    (tester) async {
      final session = Session(
        id: 's1',
        playedAt: DateTime(2026, 9, 9, 20, 30),
        status: SessionStatus.closed,
        isRanked: true,
        scoreA: 5,
        scoreB: 3,
      );
      final items = [SessionSummaryItem(session: session, playerCount: 10)];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activeTeamIdProvider.overrideWith(
              () => ActiveTeamIdNotifier(initialValue: 'qa'),
            ),
            historyFinancialStatusProvider.overrideWith((ref) async => {}),
            sessionsListProvider.overrideWith((ref) async => items),
            allSessionsProvider.overrideWith((ref) async => items),
            canWriteProvider('sport').overrideWithValue(true),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const SessionsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final chipFinder = find.byKey(const Key('sessions_filter_all'));
      expect(chipFinder, findsOneWidget);
      expect(tester.getSize(chipFinder).height, greaterThanOrEqualTo(48));
    },
  );
}
