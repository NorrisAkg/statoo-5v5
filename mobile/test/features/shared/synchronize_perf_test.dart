import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/features/shared/data/shared_service.dart';

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async => null,
    );
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('SharedService.synchronize évite le 2e GET et le 2e importSnapshot quand l’outbox est vide', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    var getCount = 0;
    server.listen((request) async {
      if (request.method == 'GET') getCount++;
      request.response
        ..statusCode = 200
        ..headers.contentType = ContentType.json
        ..write(jsonEncode({
          'token': 'tok',
          'expires_at': '2026-12-01T00:00:00Z',
          'group_id': '#12345678',
          'name': 'Perf Team',
          'members': <dynamic>[],
          'documents': <String, dynamic>{},
          'account': {'id': 'admin', 'username': 'admin', 'shared': false, 'roles': ['ADMIN', 'MEMBER']},
        }));
      await request.response.close();
    });

    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    final appDb = AppDatabase.forTesting(db);
    await appDb.initSchemaForTest(db);
    final service = SharedService(appDb);
    addTearDown(() async {
      service.dispose();
      await db.close();
      await server.close(force: true);
    });

    await service.connect(
      'http://127.0.0.1:${server.port}',
      '#12345678',
      'admin',
      'Admin-Password-2026',
    );
    getCount = 0;
    var onChangedCalls = 0;
    service.onChanged = () => onChangedCalls++;

    await service.synchronize();

    expect(getCount, 1, reason: 'Un seul GET /groups/{id} doit être effectué quand l’outbox est vide');
    expect(onChangedCalls, 1, reason: 'onChanged ne doit être appelé qu’une fois quand aucun événement outbox n’est envoyé');

    // Reprise après erreur réseau : syncWarning doit être effacé et notifié à l'UI même sans outbox
    service.syncWarning = 'Erreur réseau temporaire';
    String? warningAtLastNotification = 'unchanged';
    service.onChanged = () {
      warningAtLastNotification = service.syncWarning;
    };
    getCount = 0;

    await service.synchronize();

    expect(getCount, 1);
    expect(service.syncWarning, isNull);
    expect(
      warningAtLastNotification,
      isNull,
      reason: 'onChanged doit notifier la disparition de syncWarning même avec une outbox vide',
    );
  });
}
