import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/features/finance/domain/financial_point.dart';
import 'package:statoo/features/finance/domain/financial_report.dart';
import 'package:statoo/features/sessions/data/sessions_repository.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('FinancialTotals et FinancialReport comparent openingDate par date calendaire (parité backend)', () {
    final openingDate = DateTime.utc(2026, 10, 15, 22, 0);
    final sameDayEarlier = FinancialPoint(
      playedAt: DateTime.utc(2026, 10, 15, 0, 30),
      rate: 100,
      lines: const [FinancialLine(memberId: 'p1', contribution: 100)],
    );
    final previousDay = FinancialPoint(
      playedAt: DateTime.utc(2026, 10, 14, 23, 59),
      rate: 100,
      lines: const [FinancialLine(memberId: 'p1', contribution: 100)],
    );

    final totals = FinancialTotals.calculate(
      [previousDay, sameDayEarlier],
      openingCash: 500,
      openingDate: openingDate,
    );
    expect(totals.cash, 600, reason: 'Seul le point du même jour calendaire (15/10) doit être inclus');

    final report = FinancialReport.calculate(
      [previousDay, sameDayEarlier],
      asOf: DateTime.utc(2026, 10, 16),
      openingCash: 500,
      openingDate: openingDate,
    );
    expect(report.cash, 600);
  });

  test('SessionsRepository.closeSession bloque sous minimumPlayers en défense en profondeur', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    addTearDown(db.close);
    final appDb = AppDatabase.forTesting(db);
    await appDb.initSchemaForTest(db);

    const now = '2026-11-22T18:00:00Z';
    await db.insert('teams', {'id': 'team-1', 'name': 'Team 1', 'created_at': now});
    for (final id in ['p1', 'p2', 'p3', 'p4']) {
      await db.insert('players', {
        'id': id,
        'team_id': 'team-1',
        'name': id,
        'created_at': now,
        'updated_at': now,
      });
    }
    await db.insert('sessions', {
      'id': 's-min',
      'team_id': 'team-1',
      'played_at': now,
      'status': 'DRAFT',
      'session_type': 'CLASSIC_2',
      'score_a': 1,
      'score_b': 0,
      'result': 'A',
    });
    for (final entry in [('pt1', 'p1', 'A', 1), ('pt2', 'p2', 'A', 0), ('pt3', 'p3', 'B', 0), ('pt4', 'p4', 'B', 0)]) {
      await db.insert('participations', {
        'id': entry.$1,
        'session_id': 's-min',
        'player_id': entry.$2,
        'team': entry.$3,
        'goals': entry.$4,
      });
    }

    final repo = SqliteSessionsRepository(appDb);
    final closed = await repo.closeSession('s-min', teamId: 'team-1', minimumPlayers: 6);
    expect(closed, isFalse, reason: '4 joueurs < minimumPlayers(6) doit bloquer au niveau repository');
  });
}
