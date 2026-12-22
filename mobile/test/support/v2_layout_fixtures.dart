import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/players/domain/player.dart';
import 'package:statoo/features/ranking/domain/standing_entry.dart';
import 'package:statoo/features/stats/domain/group_totals.dart';
import 'package:statoo/features/team/application/team_provider.dart';
import 'package:statoo/features/team/domain/team_info.dart';

final List<Player> players =
    ['Lucas', 'Karim', 'Mehdi', 'Jean-Baptiste de La Fontaine'].indexed
        .map(
          (e) => Player(
            id: 'p${e.$1}',
            teamId: 'qa',
            name: e.$2,
            nickname: e.$1 == 0 ? 'Lulu' : null,
            createdAt: DateTime(2026, 9),
            updatedAt: DateTime(2026, 9),
            isActive: e.$1 != 3,
          ),
        )
        .toList();
final List<StandingEntry> standings = players
    .take(3)
    .indexed
    .map(
      (e) => StandingEntry(
        rank: e.$1 + 1,
        playerId: e.$2.id,
        name: e.$1 == 0 ? 'Jean-Baptiste de La Fontaine' : e.$2.name,
        nickname: e.$1 == 0 ? 'Le grand capitaine' : e.$2.nickname,
        isActive: true,
        matchesPlayed: 14,
        wins: 9 - e.$1,
        draws: 3,
        losses: 2 + e.$1,
        points: 30 - e.$1 * 3,
        goals: 9 - e.$1,
        assists: 11 - e.$1,
      ),
    )
    .toList();

class V2Players extends PlayersNotifier {
  @override
  Future<List<Player>> build() async => players;
}

class V2Team extends TeamInfoNotifier {
  @override
  Future<TeamInfo?> build() async =>
      const TeamInfo(id: 'qa', name: 'Statoo QA — Five du mercredi');
}

const totals = GroupTotals(
  totalSessions: 18,
  rankedSessions: 15,
  friendlySessions: 3,
  totalPlayers: 16,
  activePlayers: 14,
  totalGoals: 142,
  avgGoalsPerSession: 7.9,
  totalAssists: 94,
  totalYellowCards: 12,
  totalRedCards: 1,
  totalPlayerGoals: 142,
  unassignedGoalsDifference: 0,
);
Future<void> initializeV2Fonts() async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({});
  await initializeDateFormatting('fr_FR');
  // Load every actual shipped Poppins variant into the exact family keys used
  // by google_fonts. This avoids Flutter-test's Ahem placeholder font.
  for (final entry in {
    'regular': 'Regular',
    '500': 'Medium',
    '600': 'SemiBold',
    '700': 'Bold',
    '800': 'ExtraBold',
    '900': 'Black',
  }.entries) {
    final bytes = await rootBundle.load(
      'assets/google_fonts/Poppins-${entry.value}.ttf',
    );
    final loader = FontLoader('Poppins_${entry.key}')
      ..addFont(Future.value(bytes));
    await loader.load();
  }
  final remix = FontLoader('packages/remixicon/remix')
    ..addFont(rootBundle.load('packages/remixicon/fonts/remix.ttf'));
  await remix.load();
  // Native Material controls also need their shipped icon font under flutter_test.
  final material = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await material.load();
  AppTheme.darkTheme;
  // Separate static getters register both themes; AppTheme has no receiver.
  // ignore: cascade_invocations
  AppTheme.lightTheme;
  await GoogleFonts.pendingFonts();
}
