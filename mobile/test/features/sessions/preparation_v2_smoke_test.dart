// Material API kept for the pinned Flutter SDK.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';
import 'package:statoo/features/sessions/presentation/new_session_screen.dart';
import 'package:statoo/features/settings/application/settings_provider.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/team/application/team_provider.dart';

import '../../support/v2_layout_fixtures.dart';
import 'support/preparation_fixture.dart';

void main() {
  setUpAll(initializeV2Fonts);
  for (final composition in [false, true]) {
    testWidgets('V2 raccourcis visibles composition=$composition', (t) async {
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            activeTeamIdProvider.overrideWith(
              () => ActiveTeamIdNotifier(initialValue: 'a'),
            ),
            canWriteProvider('sport').overrideWithValue(true),
            playersListProvider.overrideWith(
              () => PreparationPlayers(preparationPlayers()),
            ),
            sessionsRepositoryProvider.overrideWithValue(
              PreparationRepository()
                ..summaries = [
                  SessionSummaryItem(
                    session: Session(
                      id: 'last',
                      playedAt: DateTime.now().subtract(
                        const Duration(days: 1),
                      ),
                      status: SessionStatus.closed,
                    ),
                    playerCount: 99,
                  ),
                ],
            ),
            activeDraftSessionProvider.overrideWith((ref) async => null),
            nextSessionReferenceProvider.overrideWith(
              (ref, date) async => 'ref',
            ),
            minPlayersPerSessionProvider.overrideWith(
              () => MinPlayersNotifier(initialValue: 2),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const NewSessionScreen(),
          ),
        ),
      );
      await t.pumpAndSettle();
      if (composition) {
        await t.tap(find.text('Continuer'));
        await t.pumpAndSettle();
        expect(find.text('Reprendre les 3 joueurs'), findsOneWidget);
      } else {
        expect(find.text('Aujourd’hui'), findsOneWidget);
        expect(find.text('Demain'), findsOneWidget);
      }
    });
  }
}
