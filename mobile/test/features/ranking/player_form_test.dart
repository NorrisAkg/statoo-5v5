import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/features/ranking/data/player_form_repository.dart';
import 'package:statoo/features/ranking/domain/player_form.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('computePlayerForms', () {
    test('calcule les 5 derniers résultats et le delta de rang entre N-1 et N', () {
      final rows = [
        // Séance 1 : p1 gagne (3 pts -> #1), p2 perd (0 pt -> #2)
        RankedParticipationRow(
          sessionId: 's1',
          playedAt: DateTime.utc(2026, 10, 1),
          playerId: 'p1',
          playerName: 'Alice',
          outcome: FormOutcome.win,
        ),
        RankedParticipationRow(
          sessionId: 's1',
          playedAt: DateTime.utc(2026, 10, 1),
          playerId: 'p2',
          playerName: 'Bob',
          outcome: FormOutcome.loss,
        ),
        // Séance 2 : p2 gagne (3 pts), p1 perd (3 pts, départage V=1 -> égalité)
        RankedParticipationRow(
          sessionId: 's2',
          playedAt: DateTime.utc(2026, 10, 8),
          playerId: 'p1',
          playerName: 'Alice',
          outcome: FormOutcome.loss,
        ),
        RankedParticipationRow(
          sessionId: 's2',
          playedAt: DateTime.utc(2026, 10, 8),
          playerId: 'p2',
          playerName: 'Bob',
          outcome: FormOutcome.win,
        ),
        // Séance 3 : p2 gagne encore (6 pts -> #1, +1), p1 fait nul (4 pts -> #2, -1)
        RankedParticipationRow(
          sessionId: 's3',
          playedAt: DateTime.utc(2026, 10, 15),
          playerId: 'p1',
          playerName: 'Alice',
          outcome: FormOutcome.draw,
        ),
        RankedParticipationRow(
          sessionId: 's3',
          playedAt: DateTime.utc(2026, 10, 15),
          playerId: 'p2',
          playerName: 'Bob',
          outcome: FormOutcome.win,
        ),
      ];

      final forms = computePlayerForms(rows);
      expect(forms['p1']!.recent, [FormOutcome.win, FormOutcome.loss, FormOutcome.draw]);
      expect(forms['p2']!.recent, [FormOutcome.loss, FormOutcome.win, FormOutcome.win]);
      expect(forms['p2']!.rankDelta, 1); // passé de #2 à #1
      expect(forms['p1']!.rankDelta, -1); // passé de #1 à #2
    });

    test('limite la forme récente aux 5 derniers matchs', () {
      final rows = [
        for (var i = 1; i <= 7; i++)
          RankedParticipationRow(
            sessionId: 's$i',
            playedAt: DateTime.utc(2026, 10, i),
            playerId: 'p1',
            playerName: 'Alice',
            outcome: i <= 2 ? FormOutcome.loss : FormOutcome.win,
          ),
      ];
      final forms = computePlayerForms(rows);
      expect(forms['p1']!.recent, hasLength(5));
      expect(forms['p1']!.recent.every((o) => o == FormOutcome.win), isTrue);
    });
  });

  test('PlayerFormRepository isole strictement par team_id', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    addTearDown(db.close);
    final appDb = AppDatabase.forTesting(db);
    await appDb.initSchemaForTest(db);

    const now = '2026-11-22T18:00:00Z';
    await db.insert('teams', {'id': 'team-1', 'name': 'T1', 'created_at': now});
    await db.insert('teams', {'id': 'team-2', 'name': 'T2', 'created_at': now});
    await db.insert('players', {'id': 'p1', 'team_id': 'team-1', 'name': 'Alice', 'created_at': now, 'updated_at': now});
    await db.insert('players', {'id': 'p2', 'team_id': 'team-2', 'name': 'Bob', 'created_at': now, 'updated_at': now});
    await db.insert('sessions', {
      'id': 's1', 'team_id': 'team-1', 'played_at': now, 'status': 'CLOSED',
      'session_type': 'CLASSIC_2', 'is_ranked': 1, 'score_a': 2, 'score_b': 1, 'result': 'A',
    });
    await db.insert('participations', {'id': 'pt1', 'session_id': 's1', 'player_id': 'p1', 'team': 'A'});

    final repo = PlayerFormRepository(appDb);
    final t1Forms = await repo.getPlayerForms(teamId: 'team-1');
    expect(t1Forms.keys, ['p1']);
    expect(t1Forms['p1']!.recent, [FormOutcome.win]);

    final t2Forms = await repo.getPlayerForms(teamId: 'team-2');
    expect(t2Forms, isEmpty);
  });
}
