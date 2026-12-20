import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/features/shared/data/shared_service.dart';

class _JoinService extends SharedService {
  _JoinService(super.database);
  @override
  Future<void> synchronize() async {
    snapshot = {
      'name': 'Groupe $groupId',
      'members': <dynamic>[],
      'documents': <String, dynamic>{},
    };
  }
}

Map<String, dynamic> identity(String group) => {
  'group_id': group,
  'token': 'token-$group',
  'expires_at': DateTime.now().add(const Duration(days: 1)).toIso8601String(),
  'account': {
    'id': 'admin-$group',
    'username': 'admin',
    'roles': ['ADMIN'],
    'shared': false,
  },
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Database db;
  late _JoinService service;
  late HttpServer server;
  late String originalUrl;
  final calls = <({String path, String? authorization})>[];
  late Future<void> Function(HttpRequest) respond;
  Future<void> json(
    HttpRequest req,
    Map<String, dynamic> value, {
    int status = 200,
  }) async {
    req.response.statusCode = status;
    req.response.headers.contentType = ContentType.json;
    req.response.write(jsonEncode(value));
    await req.response.close();
  }

  setUp(() async {
    HttpOverrides.global = null;
    FlutterSecureStorage.setMockInitialValues({});
    sqfliteFfiInit();
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    final app = AppDatabase.forTesting(db);
    await app.initSchemaForTest(db);
    calls.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    originalUrl = 'http://127.0.0.1:${server.port}';
    respond = (req) => json(req, {'detail': 'refus'}, status: 401);
    server.listen((req) async {
      calls.add((
        path: req.uri.path,
        authorization: req.headers.value('authorization'),
      ));
      if (req.uri.path == '/probe') {
        await json(req, {'ok': true});
      } else {
        await respond(req);
      }
    });
    service = _JoinService(app)
      ..baseUrl = originalUrl
      ..identity = identity('A')
      ..token = 'token-A'
      ..snapshot = {'name': 'Groupe A'};
    await service.storage.write(
      key: 'statoo_connection',
      value: jsonEncode({
        'identity': service.identity,
        'url': originalUrl,
        'token': 'token-A',
      }),
    );
  });
  tearDown(() async {
    service.dispose();
    await server.close(force: true);
    await db.close();
  });
  Future<void> expectA() async {
    expect(service.groupId, 'A');
    expect(service.token, 'token-A');
    expect(service.baseUrl, originalUrl);
    expect(service.snapshot?['name'], 'Groupe A');
    final saved = jsonDecode(
      (await service.storage.read(key: 'statoo_connection'))!,
    ) as Map;
    expect(saved['token'], 'token-A');
    expect(saved['url'], originalUrl);
    expect(await service.request('GET', '/probe'), {'ok': true});
    expect(calls.last.authorization, 'Bearer token-A');
    expect(service.canWrite('A', 'sport'), isTrue);
  }

  for (final readonly in [false, true]) {
    for (final failure in ['401', 'network', 'bad-token', 'bad-group']) {
      for (final otherServer in [false, true]) {
        test(
          'V2 rejoindre refusé préserve A : lectureSeule=$readonly $failure autreServeur=$otherServer',
          () async {
            respond = (req) async {
              if (failure == 'network') {
                final socket = await req.response.detachSocket();
                socket.destroy();
                return;
              }
              if (failure == '401') {
                await json(req, {'detail': 'refus'}, status: 401);
                return;
              }
              await json(req, {
                ...identity('B'),
                if (failure == 'bad-token') 'token': null,
                if (failure == 'bad-group') 'group_id': null,
              });
            };
            HttpServer? second;
            var target = originalUrl;
            if (otherServer) {
              second = (await HttpServer.bind(InternetAddress.loopbackIPv4, 0))
                ..listen((req) async {
                  expect(req.headers.value('authorization'), isNull);
                  await respond(req);
                });
              target = 'http://127.0.0.1:${second.port}';
              addTearDown(() => second!.close(force: true));
            }
            final future = readonly
                ? service.joinReadonly(target, 'B', 'invite')
                : service.connect(target, 'B', 'admin', 'password');
            await expectLater(future, throwsA(anything));
            await expectA();
            expect(
              calls
                  .where((c) => c.path != '/probe')
                  .every((c) => c.authorization == null),
              isTrue,
            );
          },
        );
      }
    }
  }
  test('V2 pendant une tentative en attente A reste utilisable ; succès publie B ensemble', () async {
    final entered = Completer<void>();
    final release = Completer<void>();
    respond = (req) async {
      entered.complete();
      await release.future;
      await json(req, identity('B'));
    };
    final login = service.connect(originalUrl, 'B', 'admin', 'password');
    await entered.future;
    // Release even if an assertion fails: no leaked HTTP request or timer.
    try {
      await expectA();
    } finally {
      release.complete();
      await login;
    }
    expect(service.groupId, 'B');
    expect(service.token, 'token-B');
    expect(service.baseUrl, originalUrl);
    expect(service.snapshot?['name'], 'Groupe B');
    final saved = jsonDecode(
      (await service.storage.read(key: 'statoo_connection'))!,
    ) as Map;
    expect((saved['identity'] as Map)['group_id'], 'B');
    expect(saved['token'], 'token-B');
  });
  for (final newerSucceeds in [false, true]) {
    test(
      'V2 tentative B tardive ne remplace pas la décision C succès=$newerSucceeds',
      () async {
        final bEntered = Completer<void>();
        final bRelease = Completer<void>();
        respond = (req) async {
          final body = jsonDecode(await utf8.decodeStream(req)) as Map;
          if (body['group_id'] == 'B') {
            bEntered.complete();
            await bRelease.future;
            await json(req, identity('B'));
          } else {
            await json(
              req,
              newerSucceeds ? identity('C') : {'detail': 'refus'},
              status: newerSucceeds ? 200 : 401,
            );
          }
        };
        final first = service.connect(originalUrl, 'B', 'admin', 'password');
        final cancelled = expectLater(first, throwsStateError);
        await bEntered.future;
        if (newerSucceeds) {
          await service.connect(originalUrl, 'C', 'admin', 'password');
        } else {
          await expectLater(
            service.connect(originalUrl, 'C', 'admin', 'password'),
            throwsA(anything),
          );
        }
        bRelease.complete();
        await cancelled;
        if (newerSucceeds) {
          expect(service.groupId, 'C');
          expect(service.token, 'token-C');
        } else {
          await expectA();
        }
      },
    );
  }
}
