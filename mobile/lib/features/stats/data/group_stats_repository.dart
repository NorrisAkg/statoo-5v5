import '../../../core/data/app_database.dart';
import '../domain/group_stats.dart';

/// A consistent, read-only snapshot. No cached counters or schema changes.
class GroupStatsRepository {
  GroupStatsRepository(this.database);
  final AppDatabase database;

  Future<GroupStats> getGroupStats({required String teamId}) async {
    if (teamId.isEmpty) return GroupStats.empty();
    final db = await database.database;
    return await db.transaction((txn) async {
      final roster = await txn.rawQuery(
        'SELECT COUNT(*) AS total, COALESCE(SUM(is_active),0) AS active FROM players WHERE team_id = ?',
        [teamId],
      );
      final sessions = await txn.rawQuery(
        "SELECT id, played_at, is_ranked, session_type, score_a, score_b, unassigned_goals_a, unassigned_goals_b, unassigned_goals_c, result FROM sessions WHERE team_id = ? AND status = 'CLOSED' ORDER BY played_at DESC, id DESC",
        [teamId],
      );
      final parts = await txn.rawQuery(
        "SELECT pl.id AS player_id, COALESCE(NULLIF(TRIM(pl.nickname), ''), pl.name) AS player_name, pt.session_id, pt.team, pt.goals, pt.assists, pt.yellow_cards, pt.red_cards FROM participations pt JOIN sessions s ON s.id = pt.session_id LEFT JOIN players pl ON pl.id = pt.player_id AND pl.team_id = s.team_id WHERE s.team_id = ? AND s.status = 'CLOSED'",
        [teamId],
      );
      int number(Map<String, Object?> row, String key) =>
          (row[key] as num?)?.toInt() ?? 0;
      return GroupStats.calculate(
        activePlayers: number(roster.single, 'active'),
        totalPlayers: number(roster.single, 'total'),
        invalidParticipations: parts
            .where((r) => r['player_id'] == null)
            .length,
        sessions: [
          for (final r in sessions)
            StatsSession(
              id: r['id']! as String,
              playedAt: DateTime.parse(r['played_at']! as String),
              isRanked: number(r, 'is_ranked') == 1,
              isTournament: r['session_type'] == 'TOURNAMENT_3',
              scoreA: (r['score_a'] as num?)?.toInt(),
              scoreB: (r['score_b'] as num?)?.toInt(),
              unassignedA: number(r, 'unassigned_goals_a'),
              unassignedB: number(r, 'unassigned_goals_b'),
              unassignedC: number(r, 'unassigned_goals_c'),
              result: r['result'] as String?,
            ),
        ],
        participations: [
          for (final r in parts.where((r) => r['player_id'] != null))
            StatsParticipation(
              playerId: r['player_id']! as String,
              playerName: r['player_name']! as String,
              sessionId: r['session_id']! as String,
              team: r['team']! as String,
              goals: number(r, 'goals'),
              assists: number(r, 'assists'),
              yellowCards: number(r, 'yellow_cards'),
              redCards: number(r, 'red_cards'),
            ),
        ],
      );
    });
  }
}
