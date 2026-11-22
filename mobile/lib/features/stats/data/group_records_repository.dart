import '../../../core/data/app_database.dart';
import '../domain/group_records.dart';

class GroupRecordsRepository {
  GroupRecordsRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<List<FunRecord>> getGroupRecords({required String teamId}) async {
    final db = await _appDatabase.database;
    final sessionRows = await db.rawQuery('''
      SELECT id, played_at, is_ranked, score_a, score_b, result
      FROM sessions
      WHERE team_id = ? AND status = 'CLOSED'
      ORDER BY played_at DESC
    ''', [teamId]);

    if (sessionRows.isEmpty) return const [];

    final partRows = await db.rawQuery('''
      SELECT
        COALESCE(NULLIF(TRIM(pl.nickname), ''), pl.name) AS display_name,
        pt.session_id AS session_id,
        pt.assists AS assists,
        pt.team AS team,
        s.is_ranked AS is_ranked,
        s.result AS result
      FROM participations pt
      JOIN sessions s ON s.id = pt.session_id
      JOIN players pl ON pl.id = pt.player_id AND pl.team_id = s.team_id
      WHERE s.team_id = ? AND s.status = 'CLOSED'
    ''', [teamId]);

    final sessions = sessionRows
        .map(
          (r) => ClosedSessionRecordRow(
            sessionId: r['id']! as String,
            playedAt: DateTime.parse(r['played_at']! as String),
            isRanked: (r['is_ranked'] as num?)?.toInt() == 1,
            scoreA: (r['score_a'] as num?)?.toInt(),
            scoreB: (r['score_b'] as num?)?.toInt(),
            result: r['result'] as String?,
          ),
        )
        .toList();

    final participations = partRows.map((r) {
      final isRanked = (r['is_ranked'] as num?)?.toInt() == 1;
      final team = r['team']! as String;
      final result = r['result'] as String?;
      final isDraw =
          isRanked &&
          (result == 'DRAW' ||
              result == 'DRAW_ALL' ||
              (result == 'DRAW_AB' && (team == 'A' || team == 'B')) ||
              (result == 'DRAW_BC' && (team == 'B' || team == 'C')) ||
              (result == 'DRAW_AC' && (team == 'A' || team == 'C')));
      return ParticipationRecordRow(
        playerName: r['display_name']! as String,
        sessionId: r['session_id']! as String,
        assists: (r['assists'] as num?)?.toInt() ?? 0,
        isDraw: isDraw,
      );
    }).toList();

    return computeGroupRecords(
      sessions: sessions,
      participations: participations,
    );
  }
}
