import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/core/widgets/app_error_state.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/players/domain/player.dart';
import 'package:statoo/features/players/presentation/players_screen.dart';
import 'package:statoo/features/ranking/application/ranking_providers.dart';
import 'package:statoo/features/ranking/domain/standing_entry.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/team/application/team_provider.dart';

class _ErrorPlayersNotifier extends PlayersNotifier {
  @override
  Future<List<Player>> build() async => throw Exception('DB read error');
}

class _StubPlayersNotifier extends PlayersNotifier {
  _StubPlayersNotifier(this._players);
  final List<Player> _players;

  @override
  Future<List<Player>> build() async => _players;
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  testWidgets(
    'Lot 4 — PlayersScreen shows AppErrorState (not raw error text) on provider error',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activeTeamIdProvider.overrideWith(()=>ActiveTeamIdNotifier(initialValue:'t1')),
            playersListProvider.overrideWith(_ErrorPlayersNotifier.new),
            deletablePlayerIdsProvider.overrideWith((ref) async => const <String>{}),
            standingsProvider.overrideWith((ref) async => const <StandingEntry>[]),
            canWriteProvider('members').overrideWithValue(true),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const PlayersScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AppErrorState), findsOneWidget);
      expect(find.textContaining('DB read error'), findsNothing);
      expect(find.text('Réessayer'), findsOneWidget);
    },
  );

  testWidgets(
    'Lot 4 — PlayersScreen reserves bottom padding so FAB never covers last player',
    (tester) async {
      final players = [
        Player(
          id: 'p1',
          teamId: 't1',
          name: 'Lucas',
          createdAt: DateTime(2026, 9, 1),
          updatedAt: DateTime(2026, 9, 1),
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activeTeamIdProvider.overrideWith(()=>ActiveTeamIdNotifier(initialValue:'t1')),
            playersListProvider.overrideWith(() => _StubPlayersNotifier(players)),
            deletablePlayerIdsProvider.overrideWith((ref) async => const <String>{}),
            standingsProvider.overrideWith((ref) async => const <StandingEntry>[]),
            canWriteProvider('members').overrideWithValue(true),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const PlayersScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final listView = tester.widget<ListView>(find.byType(ListView));
      final padding = listView.padding! as EdgeInsets;
      expect(padding.bottom, greaterThanOrEqualTo(88));

      final fab = tester.widget<FloatingActionButton>(
        find.byType(FloatingActionButton),
      );
      expect(fab.foregroundColor, AppTheme.lightTheme.colorScheme.onPrimary);
    },
  );
}
