import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/shared/data/shared_service.dart';
import 'package:statoo/features/shared/presentation/readonly_invite_section.dart';

void main() {
  String? clipboardText;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      (call) async => null,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboardText = (call.arguments as Map)['text'] as String?;
          return null;
        }
        return null;
      },
    );
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<(HttpServer, SharedService, List<String>)> startConnectedAdmin({
    bool initialEnabled = false,
  }) async {
    var enabled = initialEnabled;
    var counter = 0;
    final calls = <String>[];
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      calls.add('${request.method} ${request.uri.path}');
      if (request.uri.path.endsWith('/readonly-invite') &&
          request.method == 'POST') {
        enabled = true;
        counter++;
        request.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'enabled': true,
            'invite_code': 'INV$counter-CODE',
            'created_at': '2026-11-22T18:00:00Z',
          }));
      } else if (request.uri.path.endsWith('/readonly-invite') &&
          request.method == 'DELETE') {
        enabled = false;
        request.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'enabled': false}));
      } else {
        request.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'token': 'admin-token',
            'expires_at': '2026-12-01T00:00:00Z',
            'group_id': '#13120987',
            'name': 'Les Potos 5v5',
            'members': <dynamic>[],
            'documents': <String, dynamic>{},
            'readonly_invite': {
              'enabled': enabled,
              'created_at': enabled ? '2026-11-22T18:00:00Z' : null,
            },
            'account': {
              'id': 'admin',
              'username': 'admin',
              'shared': false,
              'roles': ['ADMIN', 'MEMBER'],
            },
          }));
      }
      await request.response.close();
    });

    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    final appDb = AppDatabase.forTesting(db);
    await appDb.initSchemaForTest(db);
    final service = SharedService(appDb);
    await service.connect(
      'http://127.0.0.1:${server.port}',
      '#13120987',
      'admin',
      'Admin-Password-2026',
    );
    addTearDown(() async {
      service.dispose();
      await db.close();
      await server.close(force: true);
    });
    return (server, service, calls);
  }

  testWidgets('Admin active, copie, régénère puis révoque le code d’invitation lecture seule', (tester) async {
    clipboardText = null;
    final (_, service, calls) = await startConnectedAdmin(initialEnabled: false);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ReadonlyInviteSection(
              service: service,
              groupName: 'Les Potos 5v5',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // État initial désactivé
    expect(find.text('Désactivé'), findsOneWidget);
    expect(find.text('Activer et générer un code'), findsOneWidget);

    // Activation & génération
    await tester.tap(find.text('Activer et générer un code'));
    await tester.pumpAndSettle();

    expect(calls, contains('POST /groups/%2313120987/readonly-invite'));
    expect(find.text('Actif'), findsOneWidget);
    expect(find.text('INV1-CODE'), findsOneWidget);
    expect(find.text('Copier le code'), findsOneWidget);

    // Copie dans le presse-papiers + confirmation visible
    await tester.tap(find.text('Copier le code'));
    await tester.pumpAndSettle();
    expect(clipboardText, contains('Les Potos 5v5'));
    expect(clipboardText, contains('#13120987'));
    expect(clipboardText, contains('INV1-CODE'));
    expect(find.text('Code copié'), findsOneWidget);

    // Régénération
    await tester.tap(find.text('Régénérer un code'));
    await tester.pumpAndSettle();
    expect(find.text('INV2-CODE'), findsOneWidget);

    // Révocation avec confirmation explicite
    await tester.tap(find.text("Révoquer l'accès"));
    await tester.pumpAndSettle();
    expect(find.text('Confirmer la révocation'), findsOneWidget);
    await tester.tap(find.text('Confirmer la révocation'));
    await tester.pumpAndSettle();

    expect(calls, contains('DELETE /groups/%2313120987/readonly-invite'));
    expect(find.text('Désactivé'), findsOneWidget);
    expect(find.text('INV2-CODE'), findsNothing);
  });

  testWidgets('ReadonlyInviteSection supporte 320 dp et texte 200 % sans débordement', (tester) async {
    final (_, service, _) = await startConnectedAdmin(initialEnabled: true);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 640),
          textScaler: TextScaler.linear(2.0),
        ),
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ReadonlyInviteSection(
                service: service,
                groupName: 'Les Potos 5v5',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Actif'), findsOneWidget);
    expect(find.text('Régénérer un code'), findsOneWidget);
    expect(find.text("Révoquer l'accès"), findsOneWidget);
  });

  testWidgets('ReadonlyInviteSection affiche une erreur API en ligne sans crash', (tester) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      if (request.uri.path.endsWith('/readonly-invite')) {
        request.response
          ..statusCode = 403
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({'detail': 'Droit insuffisant'}));
      } else {
        request.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write(jsonEncode({
            'token': 'admin-token',
            'expires_at': '2026-12-01T00:00:00Z',
            'group_id': '#13120987',
            'name': 'Les Potos 5v5',
            'members': <dynamic>[],
            'documents': <String, dynamic>{},
            'readonly_invite': {'enabled': false, 'created_at': null},
            'account': {
              'id': 'admin',
              'username': 'admin',
              'shared': false,
              'roles': ['ADMIN', 'MEMBER'],
            },
          }));
      }
      await request.response.close();
    });

    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    final appDb = AppDatabase.forTesting(db);
    await appDb.initSchemaForTest(db);
    final service = SharedService(appDb);
    await service.connect(
      'http://127.0.0.1:${server.port}',
      '#13120987',
      'admin',
      'Admin-Password-2026',
    );
    addTearDown(() async {
      service.dispose();
      await db.close();
      await server.close(force: true);
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ReadonlyInviteSection(
              service: service,
              groupName: 'Les Potos 5v5',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Activer et générer un code'));
    await tester.pumpAndSettle();

    expect(find.text('Droit insuffisant'), findsOneWidget);
    expect(find.text('Désactivé'), findsOneWidget);
  });
}
