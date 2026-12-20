import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/features/players/data/players_repository.dart';

void main() {
  setUpAll(sqfliteFfiInit);
  late Database db;
  late SqlitePlayersRepository repo;
  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    final app = AppDatabase.forTesting(db);
    await app.initSchemaForTest(db);
    repo = SqlitePlayersRepository(app);
    for (final group in ['g', 'h']) {
      await db.insert('teams', {
        'id': group,
        'name': group,
        'created_at': '2026-01-01',
      });
      await db.insert('players', {
        'id': 'p$group',
        'team_id': group,
        'name': group,
        'is_active': 0,
        'created_at': '2026-01-01',
        'updated_at': '2026-01-01',
      });
    }
    for (final id in ['a', 'b']) {
      await db.insert('sessions', {
        'id': id,
        'team_id': 'g',
        'played_at': '2026-10-15',
        'status': 'CLOSED',
        'session_type': id == 'b' ? 'TOURNAMENT_3' : 'CLASSIC_2',
        'result': id == 'b' ? 'C' : 'A',
        'score_a': 3,
        'score_b': 0,
      });
      await db.insert('participations', {
        'id': 'part$id',
        'session_id': id,
        'player_id': 'pg',
        'team': id == 'b' ? 'C' : 'A',
      });
    }
  });
  tearDown(() => db.close());
  test(
    'archived player history transports tournament type and C result',
    () async {
      final h = await repo.getPlayerMatchHistory('pg', teamId: 'g');
      expect(h.first.sessionId, 'b');
      expect(h.first.isTournament, isTrue);
      expect(h.first.isWin, isTrue);
      expect(h.last.isTournament, isFalse);
    },
  );
  test('team and player isolation retained', () async {
    expect(await repo.getPlayerMatchHistory('pg', teamId: 'h'), isEmpty);
    expect(await repo.getPlayerMatchHistory('ph', teamId: 'g'), isEmpty);
  });
  test('read-only history retains data and stable tie order', () async {
    final before = await db.query('meta');
    final h = await repo.getPlayerMatchHistory('pg', teamId: 'g');
    expect(h.map((m) => m.sessionId), ['b', 'a']);
    expect(await db.query('meta'), before);
  });
}
