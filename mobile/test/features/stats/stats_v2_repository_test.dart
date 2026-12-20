import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/features/stats/data/group_records_repository.dart';
import 'package:statoo/features/stats/data/group_stats_repository.dart';
import 'package:statoo/features/stats/domain/group_records.dart';

void main() {
  setUpAll(sqfliteFfiInit);
  late Database db;
  late GroupStatsRepository repo;
  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    final app = AppDatabase.forTesting(db);
    await app.initSchemaForTest(db);
    repo = GroupStatsRepository(app);
    for (final group in ['g', 'other']) {
      await db.insert('teams', {
        'id': group,
        'name': group,
        'created_at': '2020-01-01',
      });
    }
    for (final row in [
      ('p', 'g', 1),
      ('archived', 'g', 0),
      ('unused', 'g', 1),
      ('foreign', 'other', 1),
    ]) {
      await db.insert('players', {
        'id': row.$1,
        'team_id': row.$2,
        'name': 'Alex',
        'is_active': row.$3,
        'created_at': '2020-01-01',
        'updated_at': '2020-01-01',
      });
    }
  });
  tearDown(() => db.close());
  Future<void> session(
    String id, {
    String group = 'g',
    String status = 'CLOSED',
    String type = 'CLASSIC_2',
  }) async {
    await db.insert('sessions', {
      'id': id,
      'team_id': group,
      'played_at': '2020-01-01',
      'status': status,
      'session_type': type,
      'score_a': 2,
      'score_b': 1,
      'result': 'A',
    });
  }

  Future<void> part(
    String id,
    String sessionId,
    String player, {
    int goals = 1,
    String team = 'A',
  }) async {
    await db.insert('participations', {
      'id': id,
      'session_id': sessionId,
      'player_id': player,
      'team': team,
      'goals': goals,
      'assists': 0,
    });
  }

  test('empty group retains roster without invented mobilization', () async {
    final g = await repo.getGroupStats(teamId: 'g');
    expect(g.totals.activePlayers, 2);
    expect(g.totals.totalPlayers, 3);
    expect(g.mobilizedPlayers, 0);
    expect(g.totals.totalSessions, 0);
  });
  test('closed group-scoped archived included drafts and foreign sessions excluded', () async {
    await session('a');
    await session('draft', status: 'DRAFT');
    await session('foreign', group: 'other');
    await part('x', 'a', 'p', goals: 2);
    await part('y', 'a', 'archived', team: 'B');
    await part('z', 'draft', 'unused', goals: 999);
    await part('foreign', 'foreign', 'foreign', goals: 999);
    final g = await repo.getGroupStats(teamId: 'g');
    expect(g.totals.totalGoals, 3);
    expect(g.mobilizedPlayers, 2);
    expect(g.totals.totalAssists, 0);
    expect(g.integrityVerified, isTrue);
    expect(g.totals.totalSessions, 1);
  });
  test('foreign participation excluded but cannot silently verify', () async {
    await session('a');
    // Deliberately simulate a legacy corrupt database, bypassing the insert guard.
    await db.execute(
      'DROP TRIGGER IF EXISTS trg_participations_same_team_insert',
    );
    await part('foreign', 'a', 'foreign', goals: 999);
    final g = await repo.getGroupStats(teamId: 'g');
    expect(g.totals.totalPlayerGoals, 0);
    expect(g.mobilizedPlayers, 0);
    expect(g.invalidParticipations, 1);
    expect(g.integrityVerified, isFalse);
  });
  test('tournament computed from contributions not stale scores', () async {
    await session('t', type: 'TOURNAMENT_3');
    await part('x', 't', 'p', goals: 7);
    final g = await repo.getGroupStats(teamId: 'g');
    expect(g.totals.totalGoals, 7);
    expect(g.classicSessions, 0);
  });
  test('read is immutable, 500 sessions bounded queries', () async {
    await db.transaction((t) async {
      for (var i = 0; i < 500; i++) {
        await t.insert('sessions', {
          'id': 's$i',
          'team_id': 'g',
          'played_at': '2020-01-01',
          'status': 'CLOSED',
          'score_a': 0,
          'score_b': 0,
        });
      }
    });
    final before = await db.query('meta');
    final g = await repo.getGroupStats(teamId: 'g');
    expect(g.totals.totalSessions, 500);
    expect(g.integrityVerified, isTrue);
    expect(await db.query('meta'), before);
  });
  test('concurrent reads return coherent identical snapshots', () async {
    await session('a');
    final snapshots = await Future.wait([
      repo.getGroupStats(teamId: 'g'),
      repo.getGroupStats(teamId: 'g'),
    ]);
    expect(snapshots.map((s) => s.totals.totalSessions), [1, 1]);
  });
  test('empty team id never reads a foreign group', () async {
    await session('a');
    final g = await repo.getGroupStats(teamId: '');
    expect(g.totals.totalSessions, 0);
  });
  test('legacy records API also excludes impossible assist records', () async {
    await session('a');
    await part('x', 'a', 'p', goals: 2);
    await part('y', 'a', 'archived', team: 'B');
    await db.update(
      'participations',
      {'assists': 2},
      where: 'id = ?',
      whereArgs: ['x'],
    );
    final app = AppDatabase.forTesting(db);
    final records = await GroupRecordsRepository(app)
        .getGroupRecords(teamId: 'g');
    expect(
      records.where((r) => r.kind == FunRecordKind.topMatchAssists),
      isEmpty,
    );
  });
  test('database error propagated, not false empty', () async {
    await db.execute('DROP TABLE participations');
    await expectLater(
      repo.getGroupStats(teamId: 'g'),
      throwsA(isA<DatabaseException>()),
    );
  });
}
