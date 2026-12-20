import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/features/finance/data/finance_repository.dart';
import 'package:statoo/features/finance/domain/financial_point.dart';
import 'package:statoo/features/shared/data/shared_service.dart';

void main() {
  setUpAll(sqfliteFfiInit);
  late Database db;
  late FinanceRepository repo;
  setUp(() async {
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    final app = AppDatabase.forTesting(db);
    await app.initSchemaForTest(db);
    repo = FinanceRepository(app, SharedService(app));
    for (final g in ['g', 'other']) {
      await db.insert('teams', {
        'id': g,
        'name': g,
        'created_at': '2020-01-01',
      });
    }
  });
  tearDown(() => db.close());
  Future<void> session(String id, {String group = 'g'}) => db
      .insert('sessions', {
        'id': id,
        'team_id': group,
        'played_at': '2020-01-15T20:30:00',
        'status': 'CLOSED',
      })
      .then((_) {});
  Future<void> meta(String key, String value) =>
      db.insert('meta', {'key': key, 'value': value}).then((_) {});
  Future<void> point(String id, {String group = 'g', bool cancelled = false}) =>
      meta(
        'finance_point_${group}_$id',
        jsonEncode(
          FinancialPoint(
            playedAt: DateTime(2020, 1, 15),
            rate: 100,
            lines: const [],
            cancelled: cancelled,
          ).toJson(),
        ),
      );
  test('empty group has no points', () async {
    expect(await repo.sessionPoints('g'), isEmpty);
  });
  test('legacy ids and same date stay distinct', () async {
    await session('a');
    await session('b');
    await point('a');
    expect((await repo.sessionPoints('g')).keys, ['a']);
  });
  test('canonical aliases resolve without writing metadata', () async {
    await session('a');
    await session('b');
    await meta('shared_occurrence_a', 'ref');
    await meta('shared_occurrence_b', 'ref');
    await meta('shared_finance_alias_g_ref', 'financial-only');
    await point('financial-only');
    final before = await db.query('meta');
    expect((await repo.sessionPoints('g')).keys.toSet(), {'a', 'b'});
    expect(await db.query('meta'), before);
  });
  test('group isolation even when references collide', () async {
    await session('a');
    await session('b', group: 'other');
    await meta('shared_occurrence_a', 'ref');
    await meta('shared_occurrence_b', 'ref');
    await meta('shared_finance_alias_other_ref', 'b');
    await point('b', group: 'other');
    expect(await repo.sessionPoints('g'), isEmpty);
    expect((await repo.sessionPoints('other')).keys, ['b']);
  });
  test(
    'cancelled is retained and financial-only periods not added as sports',
    () async {
      await session('a');
      await point('a', cancelled: true);
      await point('financial-only');
      final points = await repo.sessionPoints('g');
      expect(points.keys, ['a']);
      expect(points['a']!.cancelled, isTrue);
    },
  );
  test('corrupted saved point errors instead of false pending', () async {
    await session('a');
    await meta('finance_point_g_a', 'broken');
    await expectLater(repo.sessionPoints('g'), throwsFormatException);
  });
  test('500 sessions read in batch without new metadata', () async {
    await db.transaction((t) async {
      for (var i = 0; i < 500; i++) {
        await t.insert('sessions', {
          'id': 's$i',
          'team_id': 'g',
          'played_at': '2020-01-15T20:30:00',
          'status': 'CLOSED',
        });
        await t.insert('meta', {
          'key': 'finance_point_g_s$i',
          'value': jsonEncode(
            FinancialPoint(
              playedAt: DateTime(2020),
              rate: 0,
              lines: const [],
            ).toJson(),
          ),
        });
      }
    });
    expect((await repo.sessionPoints('g')).length, 500);
    expect(
      (await db.query('meta'))
          .where((r) => (r['key']! as String).startsWith('shared_occurrence_')),
      isEmpty,
    );
  });
}
