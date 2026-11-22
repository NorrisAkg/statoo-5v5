import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/features/stats/data/group_records_repository.dart';
import 'package:statoo/features/stats/domain/group_records.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('computeGroupRecords', () {
    test('calcule match le plus fou, plus grosse raclée, roi du nul et meilleur passeur sur 1 match', () {
      final sessions = [
        ClosedSessionRecordRow(
          sessionId: 's1',
          playedAt: DateTime.utc(2026, 10, 1),
          scoreA: 7,
          scoreB: 6, // 13 buts -> match le plus fou
          result: 'A',
          isRanked: true,
        ),
        ClosedSessionRecordRow(
          sessionId: 's2',
          playedAt: DateTime.utc(2026, 10, 8),
          scoreA: 8,
          scoreB: 1, // écart 7 -> plus grosse raclée
          result: 'A',
          isRanked: true,
        ),
        ClosedSessionRecordRow(
          sessionId: 's3',
          playedAt: DateTime.utc(2026, 10, 15),
          scoreA: 3,
          scoreB: 3,
          result: 'DRAW',
          isRanked: true,
        ),
      ];
      final participations = [
        const ParticipationRecordRow(
          playerName: 'Lucas',
          sessionId: 's1',
          assists: 4,
          isDraw: false,
        ),
        const ParticipationRecordRow(
          playerName: 'Karim',
          sessionId: 's3',
          assists: 1,
          isDraw: true,
        ),
      ];

      final records = computeGroupRecords(
        sessions: sessions,
        participations: participations,
      );
      final byKind = {for (final r in records) r.kind: r};

      expect(byKind[FunRecordKind.wildestMatch]!.value, '13 buts');
      expect(byKind[FunRecordKind.biggestWin]!.value, '8 – 1');
      expect(byKind[FunRecordKind.drawKing]!.value, 'Karim');
      expect(byKind[FunRecordKind.topMatchAssists]!.value, '4 passes');
      expect(byKind[FunRecordKind.topMatchAssists]!.subtitle, contains('Lucas'));
    });

    test('retourne une liste vide sans séances', () {
      expect(
        computeGroupRecords(sessions: const [], participations: const []),
        isEmpty,
      );
    });
  });

  test('GroupRecordsRepository respecte le scoping multi-tenant team_id', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    addTearDown(db.close);
    final appDb = AppDatabase.forTesting(db);
    await appDb.initSchemaForTest(db);

    const now = '2026-11-22T18:00:00Z';
    await db.insert('teams', {'id': 'team-1', 'name': 'T1', 'created_at': now});
    await db.insert('teams', {'id': 'team-2', 'name': 'T2', 'created_at': now});
    await db.insert('players', {'id': 'p1', 'team_id': 'team-1', 'name': 'Alice', 'created_at': now, 'updated_at': now});
    await db.insert('sessions', {
      'id': 's1', 'team_id': 'team-1', 'played_at': now, 'status': 'CLOSED',
      'session_type': 'CLASSIC_2', 'is_ranked': 1, 'score_a': 6, 'score_b': 2, 'result': 'A',
    });
    await db.insert('participations', {'id': 'pt1', 'session_id': 's1', 'player_id': 'p1', 'team': 'A', 'assists': 3});

    final repo = GroupRecordsRepository(appDb);
    final t1 = await repo.getGroupRecords(teamId: 'team-1');
    expect(t1, isNotEmpty);

    final t2 = await repo.getGroupRecords(teamId: 'team-2');
    expect(t2, isEmpty);
  });
}
