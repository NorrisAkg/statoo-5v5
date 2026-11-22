import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/features/players/data/player_chemistry_repository.dart';
import 'package:statoo/features/players/domain/player_chemistry.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('computePlayerChemistry', () {
    test('ignore les paires sous le seuil minMatches (3) et identifie Meilleur complice + Bête noire', () {
      final rows = [
        // 2 matchs seulement avec Karim -> ignoré (< 3)
        const CoParticipationRow(otherPlayerId: 'p2', otherName: 'Karim', sameTeam: true, isWin: true, isLoss: false, isDraw: false),
        const CoParticipationRow(otherPlayerId: 'p2', otherName: 'Karim', sameTeam: true, isWin: true, isLoss: false, isDraw: false),
        // 3 matchs avec Lucas (2V 1N -> 67%) -> Meilleur complice
        const CoParticipationRow(otherPlayerId: 'p3', otherName: 'Lucas', sameTeam: true, isWin: true, isLoss: false, isDraw: false),
        const CoParticipationRow(otherPlayerId: 'p3', otherName: 'Lucas', sameTeam: true, isWin: true, isLoss: false, isDraw: false),
        const CoParticipationRow(otherPlayerId: 'p3', otherName: 'Lucas', sameTeam: true, isWin: false, isLoss: false, isDraw: true),
        // 4 matchs contre Mehdi (3D 1V -> 75% défaites) -> Bête noire
        const CoParticipationRow(otherPlayerId: 'p4', otherName: 'Mehdi', sameTeam: false, isWin: false, isLoss: true, isDraw: false),
        const CoParticipationRow(otherPlayerId: 'p4', otherName: 'Mehdi', sameTeam: false, isWin: false, isLoss: true, isDraw: false),
        const CoParticipationRow(otherPlayerId: 'p4', otherName: 'Mehdi', sameTeam: false, isWin: false, isLoss: true, isDraw: false),
        const CoParticipationRow(otherPlayerId: 'p4', otherName: 'Mehdi', sameTeam: false, isWin: true, isLoss: false, isDraw: false),
      ];

      final chemistry = computePlayerChemistry(rows);
      expect(chemistry.bestAlly, isNotNull);
      expect(chemistry.bestAlly!.playerId, 'p3');
      expect(chemistry.bestAlly!.matches, 3);
      expect(chemistry.bestAlly!.wins, 2);

      expect(chemistry.nemesis, isNotNull);
      expect(chemistry.nemesis!.playerId, 'p4');
      expect(chemistry.nemesis!.matches, 4);
      expect(chemistry.nemesis!.losses, 3);
    });
  });

  test('PlayerChemistryRepository respecte le scoping multi-tenant team_id', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    addTearDown(db.close);
    final appDb = AppDatabase.forTesting(db);
    await appDb.initSchemaForTest(db);

    const now = '2026-11-22T18:00:00Z';
    await db.insert('teams', {'id': 'team-1', 'name': 'Team 1', 'created_at': now});
    await db.insert('teams', {'id': 'team-2', 'name': 'Team 2', 'created_at': now});
    for (final p in [
      ('p1', 'team-1', 'Alice'),
      ('p2', 'team-1', 'Bob'),
      ('p3', 'team-1', 'Chloé'),
      ('q1', 'team-2', 'Other1'),
      ('q2', 'team-2', 'Other2'),
    ]) {
      await db.insert('players', {
        'id': p.$1,
        'team_id': p.$2,
        'name': p.$3,
        'created_at': now,
        'updated_at': now,
      });
    }

    // 3 séances clôturées classées dans team-1 : Alice + Bob gagnent 3 fois contre Chloé
    for (var i = 1; i <= 3; i++) {
      await db.insert('sessions', {
        'id': 's$i',
        'team_id': 'team-1',
        'played_at': '2026-11-0${i}T18:00:00Z',
        'status': 'CLOSED',
        'session_type': 'CLASSIC_2',
        'is_ranked': 1,
        'score_a': 3,
        'score_b': 1,
        'result': 'A',
      });
      await db.insert('participations', {'id': 'pt-${i}a', 'session_id': 's$i', 'player_id': 'p1', 'team': 'A'});
      await db.insert('participations', {'id': 'pt-${i}b', 'session_id': 's$i', 'player_id': 'p2', 'team': 'A'});
      await db.insert('participations', {'id': 'pt-${i}c', 'session_id': 's$i', 'player_id': 'p3', 'team': 'B'});
    }

    final repo = PlayerChemistryRepository(appDb);
    final chemAlice = await repo.getPlayerChemistry('p1', teamId: 'team-1');
    expect(chemAlice.bestAlly?.playerId, 'p2');
    expect(chemAlice.bestAlly?.wins, 3);
    expect(chemAlice.nemesis, isNull); // Alice n'a pas perdu contre Chloé

    final chemChloe = await repo.getPlayerChemistry('p3', teamId: 'team-1');
    expect(chemChloe.nemesis?.playerId, anyOf('p1', 'p2'));
    expect(chemChloe.nemesis?.losses, 3);

    // Isolation multi-tenant : requête avec team-2 ne retourne aucune donnée de team-1
    final chemWrongTeam = await repo.getPlayerChemistry('p1', teamId: 'team-2');
    expect(chemWrongTeam.isEmpty, isTrue);
  });
}
