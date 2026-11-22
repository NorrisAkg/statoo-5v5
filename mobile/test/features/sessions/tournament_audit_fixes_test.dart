import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/features/sessions/data/live_stats_repository.dart';
import 'package:statoo/features/sessions/data/sessions_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<(Database, AppDatabase)> openTestDb() async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    final appDb = AppDatabase.forTesting(db);
    await appDb.initSchemaForTest(db);
    return (db, appDb);
  }

  test('TOURNAMENT_3: saisie live à 0 victoire laisse result = null et empêche la clôture locale', () async {
    final (db, appDb) = await openTestDb();
    addTearDown(db.close);

    const now = '2026-11-22T18:00:00Z';
    await db.insert('teams', {'id': 'team-1', 'name': 'Team 1', 'created_at': now});
    for (final entry in [
      ('p1', 'A'),
      ('p2', 'A'),
      ('p3', 'B'),
      ('p4', 'B'),
      ('p5', 'C'),
      ('p6', 'C'),
    ]) {
      await db.insert('players', {
        'id': entry.$1,
        'team_id': 'team-1',
        'name': entry.$1,
        'created_at': now,
        'updated_at': now,
      });
    }
    await db.insert('sessions', {
      'id': 'sess-t3',
      'team_id': 'team-1',
      'played_at': now,
      'status': 'DRAFT',
      'session_type': 'TOURNAMENT_3',
      'is_ranked': 1,
      'wins_a': 0,
      'wins_b': 0,
      'wins_c': 0,
    });
    await db.insert('meta', {'key': 'active_session_id_team-1', 'value': 'sess-t3'});
    for (final entry in [
      ('part-1', 'p1', 'A'),
      ('part-2', 'p2', 'A'),
      ('part-3', 'p3', 'B'),
      ('part-4', 'p4', 'B'),
      ('part-5', 'p5', 'C'),
      ('part-6', 'p6', 'C'),
    ]) {
      await db.insert('participations', {
        'id': entry.$1,
        'session_id': 'sess-t3',
        'player_id': entry.$2,
        'team': entry.$3,
      });
    }

    final liveRepo = LiveStatsRepository(appDb);
    await liveRepo.apply('team-1', 'sess-t3', {
      'type': 'goal',
      'team': 'A',
      'scorer': 'p1',
    });

    final afterGoal = (await db.query('sessions', where: 'id = ?', whereArgs: ['sess-t3'])).single;
    expect(afterGoal['result'], isNull, reason: 'Un tournoi à 0 victoire ne doit jamais écrire DRAW_ALL');

    final sessionsRepo = SqliteSessionsRepository(appDb);
    final closed = await sessionsRepo.closeSession('sess-t3', teamId: 'team-1');
    expect(closed, isFalse, reason: 'La clôture doit être bloquée sans aucune victoire enregistrée');

    // Même si une donnée héritée contient DRAW_ALL à 0 victoire, la clôture reste bloquée
    await db.update('sessions', {'result': 'DRAW_ALL'}, where: 'id = ?', whereArgs: ['sess-t3']);
    final closedLegacy = await sessionsRepo.closeSession('sess-t3', teamId: 'team-1');
    expect(closedLegacy, isFalse);
  });

  test('v_group_totals compte les buts des tournois 3 équipes (score_a/b NULL) et isole les groupes', () async {
    final (db, _) = await openTestDb();
    addTearDown(db.close);

    const now = '2026-11-22T18:00:00Z';
    await db.insert('teams', {'id': 'team-1', 'name': 'Team 1', 'created_at': now});
    await db.insert('teams', {'id': 'team-2', 'name': 'Team 2', 'created_at': now});
    await db.insert('players', {'id': 'p1', 'team_id': 'team-1', 'name': 'Alice', 'created_at': now, 'updated_at': now});
    await db.insert('players', {'id': 'p2', 'team_id': 'team-1', 'name': 'Bob', 'created_at': now, 'updated_at': now});
    await db.insert('players', {'id': 'p3', 'team_id': 'team-2', 'name': 'Other', 'created_at': now, 'updated_at': now});

    // Séance classique (score 3-2 => 5 buts)
    await db.insert('sessions', {
      'id': 's-classic',
      'team_id': 'team-1',
      'played_at': '2026-11-15T18:00:00Z',
      'status': 'CLOSED',
      'session_type': 'CLASSIC_2',
      'score_a': 3,
      'score_b': 2,
      'result': 'A',
    });
    await db.insert('participations', {
      'id': 'pt-1',
      'session_id': 's-classic',
      'player_id': 'p1',
      'team': 'A',
      'goals': 3,
    });
    await db.insert('participations', {
      'id': 'pt-2',
      'session_id': 's-classic',
      'player_id': 'p2',
      'team': 'B',
      'goals': 2,
    });

    // Séance tournoi 3 équipes (score_a/b NULL, 4 buts joueurs + 1 but non attribué => 5 buts)
    await db.insert('sessions', {
      'id': 's-t3',
      'team_id': 'team-1',
      'played_at': now,
      'status': 'CLOSED',
      'session_type': 'TOURNAMENT_3',
      'wins_a': 2,
      'wins_b': 1,
      'wins_c': 0,
      'result': 'A',
      'unassigned_goals_a': 1,
    });
    await db.insert('participations', {
      'id': 'pt-3',
      'session_id': 's-t3',
      'player_id': 'p1',
      'team': 'A',
      'goals': 4,
    });

    // Autre groupe (isolation multi-tenant)
    await db.insert('sessions', {
      'id': 's-other',
      'team_id': 'team-2',
      'played_at': now,
      'status': 'CLOSED',
      'session_type': 'TOURNAMENT_3',
      'wins_a': 1,
      'wins_b': 0,
      'wins_c': 0,
      'result': 'A',
    });
    await db.insert('participations', {
      'id': 'pt-4',
      'session_id': 's-other',
      'player_id': 'p3',
      'team': 'A',
      'goals': 7,
    });

    final row1 = (await db.query('v_group_totals', where: 'team_id = ?', whereArgs: ['team-1'])).single;
    expect(row1['total_sessions'], 2);
    expect(row1['total_goals'], 10, reason: '5 buts classique + 5 buts tournoi (4 joueurs + 1 non attribué)');
    expect(row1['avg_goals_per_session'], 5.0);
    expect(row1['total_player_goals'], 9);

    final row2 = (await db.query('v_group_totals', where: 'team_id = ?', whereArgs: ['team-2'])).single;
    expect(row2['total_sessions'], 1);
    expect(row2['total_goals'], 7);
    expect(row2['avg_goals_per_session'], 7.0);
  });
}
