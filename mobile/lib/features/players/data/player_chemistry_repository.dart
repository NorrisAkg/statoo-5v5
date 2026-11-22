import '../../../core/data/app_database.dart';
import '../domain/player_chemistry.dart';

class PlayerChemistryRepository {
  PlayerChemistryRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<PlayerChemistry> getPlayerChemistry(
    String playerId, {
    required String teamId,
    int minMatches = PlayerChemistry.minSharedMatches,
  }) async {
    final db = await _appDatabase.database;
    final rawRows = await db.rawQuery('''
      SELECT
        p2.player_id AS other_player_id,
        pl.name AS other_name,
        pl.nickname AS other_nickname,
        pl.avatar_url AS other_avatar_url,
        p1.team AS my_team,
        p2.team AS other_team,
        s.result AS result
      FROM participations p1
      JOIN participations p2
        ON p1.session_id = p2.session_id AND p1.player_id != p2.player_id
      JOIN sessions s
        ON s.id = p1.session_id
      JOIN players pl
        ON pl.id = p2.player_id AND pl.team_id = s.team_id
      WHERE s.team_id = ?
        AND s.status = 'CLOSED'
        AND s.is_ranked = 1
        AND p1.player_id = ?
    ''', [teamId, playerId]);

    final rows = rawRows.map((r) {
      final myTeam = r['my_team']! as String;
      final otherTeam = r['other_team']! as String;
      final result = r['result'] as String?;
      final isWin = result == myTeam;
      final isDraw =
          result == 'DRAW' ||
          result == 'DRAW_ALL' ||
          (result == 'DRAW_AB' && (myTeam == 'A' || myTeam == 'B')) ||
          (result == 'DRAW_BC' && (myTeam == 'B' || myTeam == 'C')) ||
          (result == 'DRAW_AC' && (myTeam == 'A' || myTeam == 'C'));
      final isLoss = result != null && !isWin && !isDraw;

      return CoParticipationRow(
        otherPlayerId: r['other_player_id']! as String,
        otherName: r['other_name']! as String,
        otherNickname: r['other_nickname'] as String?,
        otherAvatarUrl: r['other_avatar_url'] as String?,
        sameTeam: myTeam == otherTeam,
        isWin: isWin,
        isLoss: isLoss,
        isDraw: isDraw,
      );
    }).toList();

    return computePlayerChemistry(rows, minMatches: minMatches);
  }
}
