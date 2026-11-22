import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:statoo/core/data/app_database.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('Schéma neuf crée les index, impose sessions.team_id NOT NULL et aligne schema_version', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    addTearDown(db.close);

    final appDb = AppDatabase.forTesting(db);
    await appDb.initSchemaForTest(db);

    final indexes = (await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='index'",
    )).map((r) => r['name'] as String).toSet();
    expect(indexes, contains('idx_players_team'));
    expect(indexes, contains('idx_sessions_team_date'));
    expect(indexes, contains('idx_participations_player'));

    final sessionCols = await db.rawQuery('PRAGMA table_info(sessions)');
    final teamIdCol = sessionCols.firstWhere((c) => c['name'] == 'team_id');
    expect(teamIdCol['notnull'], 1, reason: 'sessions.team_id doit être NOT NULL sur base neuve');

    final versionRow = (await db.query(
      'meta',
      where: 'key = ?',
      whereArgs: ['schema_version'],
    )).single;
    expect(versionRow['value'], '${AppDatabase.schemaVersion}');
  });

  test('migrateTeamAppearance est idempotent et seedDemoData respecte les triggers multi-tenant', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    addTearDown(db.close);

    final appDb = AppDatabase.forTesting(db);
    await appDb.initSchemaForTest(db);

    // migrateTeamAppearance ne doit pas lever d'erreur si les colonnes existent déjà
    await appDb.migrateTeamAppearance(db);
    await appDb.migrateTeamAppearance(db);

    // seedDemoData doit réussir avec les triggers multi-tenant actifs
    await appDb.seedDemoData(db);
    final nullTeamSessions = await db.query(
      'sessions',
      where: 'team_id IS NULL',
    );
    expect(nullTeamSessions, isEmpty);
  });
}
