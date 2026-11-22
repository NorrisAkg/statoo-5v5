import '../../../core/data/app_database.dart';
import '../domain/player_form.dart';

class PlayerFormRepository {
  PlayerFormRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<Map<String, PlayerFormInfo>> getPlayerForms({
    required String teamId,
  }) async {
    final db = await _appDatabase.database;
    final rawRows = await db.rawQuery('''
      SELECT
        s.id AS session_id,
        s.played_at AS played_at,
        pt.player_id AS player_id,
        pl.name AS player_name,
        pt.team AS team,
        s.result AS result
      FROM participations pt
      JOIN sessions s ON s.id = pt.session_id
      JOIN players pl ON pl.id = pt.player_id AND pl.team_id = s.team_id
      WHERE s.team_id = ?
        AND s.status = 'CLOSED'
        AND s.is_ranked = 1
        AND s.result IS NOT NULL
      ORDER BY s.played_at ASC, s.id ASC
    ''', [teamId]);

    final rows = rawRows.map((r) {
      final team = r['team']! as String;
      final result = r['result']! as String;
      final isWin = result == team;
      final isDraw =
          result == 'DRAW' ||
          result == 'DRAW_ALL' ||
          (result == 'DRAW_AB' && (team == 'A' || team == 'B')) ||
          (result == 'DRAW_BC' && (team == 'B' || team == 'C')) ||
          (result == 'DRAW_AC' && (team == 'A' || team == 'C'));
      return RankedParticipationRow(
        sessionId: r['session_id']! as String,
        playedAt: DateTime.parse(r['played_at']! as String),
        playerId: r['player_id']! as String,
        playerName: r['player_name']! as String,
        outcome: isWin
            ? FormOutcome.win
            : isDraw
            ? FormOutcome.draw
            : FormOutcome.loss,
      );
    }).toList();

    return computePlayerForms(rows);
  }
}
