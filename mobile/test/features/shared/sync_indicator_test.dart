import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/players/domain/player.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/shared/data/shared_service.dart';
import 'package:statoo/features/shared/domain/sync_status.dart';
import 'package:statoo/features/team/application/team_provider.dart';

class Transport extends SharedService {
  Transport(super.database);
  Completer<void>? gate;
  Error? failure;
  int gets = 0;
  List<Map<String, dynamic>> members = [];
  @override
  Future<Map<String, dynamic>> request(
    String method,
    String path, [
    Object? body,
  ]) async {
    if (method == 'POST' && path == '/auth/logout') return {};
    if (method == 'POST') return {'status': 'accepted', 'revision': 1};
    gets++;
    await gate?.future;
    if (failure != null) throw failure!;
    return {
      'name': 'Test',
      'account': {
        'id': accountId,
        'roles': ['ADMIN'],
      },
      'members': members,
      'documents': <String, dynamic>{},
    };
  }
}

class Roster extends PlayersNotifier {
  Roster([this.initial = const []]);
  final List<Player> initial;
  @override
  Future<List<Player>> build() async => initial;
  void change([List<Player>? players]) => state = AsyncData(
    players ??
        [
          Player(
            id: 'local',
            teamId: 'g',
            name: 'Nouveau',
            createdAt: DateTime(2026),
            updatedAt: DateTime(2026),
          ),
        ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);
  late Database db;
  late Transport service;
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    final app = AppDatabase.forTesting(db);
    await app.initSchemaForTest(db);
    service = Transport(app)
      ..identity = {
        'group_id': 'g',
        'expires_at': '2099-01-01T00:00:00Z',
        'account': {
          'id': 'a',
          'roles': ['ADMIN'],
        },
      };
  });
  tearDown(() async {
    service.dispose();
    await db.close();
  });
  String status([String? group = 'g']) => service.syncStatusFor(group).name;
  Future<void> event(
    String state, {
    String group = 'g',
    String actor = 'a',
  }) async {
    await db.insert('meta', {
      'key': 'outbox_$group-$actor',
      'value': jsonEncode({
        'group_id': group,
        'actor': actor,
        'status': state,
        'domain': 'sport',
        'occurrence_id': 'x',
        'local_session_id': 'x',
        'payload': {'is_active': false},
        if (state == 'rejected' || state == 'blocked') 'error': 'Refus',
      }),
    });
  }

  test('SY09 provider réactif suit succès puis écriture sans invalider les données', () async {
    final container = ProviderContainer(
      overrides: [sharedServiceProvider.overrideWithValue(service)],
    );
    addTearDown(container.dispose);
    final states = <String>[];
    final subscription = container.listen(
      sharedSyncStatusProvider('g'),
      (_, value) => states.add(value.name),
      fireImmediately: true,
    );
    addTearDown(subscription.close);
    await Future<void>.delayed(Duration.zero);
    service.gate = Completer<void>();
    final work = service.synchronize();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(container.read(sharedSyncStatusProvider('g')).name, 'syncing');
    service.gate!.complete();
    await work;
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(container.read(sharedSyncStatusProvider('g')).name, 'upToDate');
    await service.enqueue(db, 'g', 'sport', 's', {
      'session': {'played_at': '2026-12-15'},
    });
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(container.read(sharedSyncStatusProvider('g')).name, 'pending');
    expect(
      states,
      containsAllInOrder(['unverified', 'syncing', 'upToDate', 'pending']),
    );
  });
  test('SY12 membre modifié localement ne reste pas à jour', () async {
    final container = ProviderContainer(
      overrides: [
        sharedServiceProvider.overrideWithValue(service),
        activeTeamIdProvider.overrideWith(
          () => ActiveTeamIdNotifier(initialValue: 'g'),
        ),
        playersListProvider.overrideWith(Roster.new),
      ],
    );
    addTearDown(container.dispose);
    container.listen(sharedSyncStatusProvider('g'), (_, value) {});
    await container.read(playersListProvider.future);
    await service.synchronize();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(container.read(sharedSyncStatusProvider('g')).name, 'upToDate');
    (container.read(playersListProvider.notifier) as Roster).change();
    expect(container.read(sharedSyncStatusProvider('g')).name, 'review');
  });
  test(
    'SY13 délai expiration sûr pour navigateur, échéance proche et passée',
    () {
      final now = DateTime.utc(2026, 12, 15);
      expect(
        syncExpiryDelay(now.add(const Duration(days: 30)), now),
        const Duration(days: 1),
      );
      expect(
        syncExpiryDelay(now.add(const Duration(minutes: 5)), now),
        const Duration(minutes: 5),
      );
      expect(syncExpiryDelay(now, now), Duration.zero);
      expect(
        syncExpiryDelay(now.subtract(const Duration(seconds: 1)), now),
        Duration.zero,
      );
    },
  );
  test('SY14 enqueue ancien compte ne salit pas le nouveau', () async {
    final entered = Completer<void>();
    final release = Completer<void>();
    final blocker = db.transaction((txn) async {
      entered.complete();
      await release.future;
    });
    await entered.future;
    final work = service.enqueue(db, 'g', 'sport', 's', {
      'session': {'played_at': '2026-12-15'},
    });
    final checked = expectLater(work, throwsStateError);
    service.identity!['account'] = {
      'id': 'b',
      'roles': ['ADMIN'],
    };
    release.complete();
    await blocker;
    await checked;
    expect(status(), 'unverified');
    final outbox = await db.query(
      'meta',
      where: 'key LIKE ?',
      whereArgs: ['outbox_%'],
    );
    expect(outbox, isEmpty);
  });
  for (final field in ['name', 'nickname', 'avatar', 'active']) {
    test(
      'SY12 modification locale $field attend confirmation distante',
      () async {
        final original = Player(
          id: 'p',
          teamId: 'g',
          name: 'Lucas',
          createdAt: DateTime(2026),
          updatedAt: DateTime(2026),
        );
        service.members = [
          {'id': 'p', 'name': 'Lucas', 'is_active': true},
        ];
        final container = ProviderContainer(
          overrides: [
            sharedServiceProvider.overrideWithValue(service),
            activeTeamIdProvider.overrideWith(
              () => ActiveTeamIdNotifier(initialValue: 'g'),
            ),
            playersListProvider.overrideWith(() => Roster([original])),
          ],
        );
        addTearDown(container.dispose);
        container.listen(sharedSyncStatusProvider('g'), (_, value) {});
        await container.read(playersListProvider.future);
        await service.synchronize();
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(
          container.read(sharedSyncStatusProvider('g')),
          SyncStatus.upToDate,
        );
        final changed = switch (field) {
          'name' => original.copyWith(name: 'Autre'),
          'nickname' => original.copyWith(nickname: 'Capitaine'),
          'avatar' => original.copyWith(avatarUrl: 'data:photo'),
          _ => original.copyWith(isActive: false),
        };
        (container.read(playersListProvider.notifier) as Roster).change([
          changed,
        ]);
        expect(
          container.read(sharedSyncStatusProvider('g')),
          SyncStatus.review,
        );
      },
    );
  }
  test(
    'SY03 reprise du cache ne prouve pas un succès dans la nouvelle connexion',
    () async {
      service.baseUrl = 'https://qa.invalid';
      service.token = 'fixture';
      await service.synchronize();
      expect(status(), 'upToDate');
      final restored = Transport(service.database);
      addTearDown(restored.dispose);
      await restored.load();
      expect(restored.snapshot, isNotNull);
      expect(restored.syncStatusFor('g'), SyncStatus.unverified);
    },
  );
  test('SY01-03 local, protégé, expiré et cache non vérifié', () async {
    expect(status(), 'unverified');
    expect(status(null), 'local');
    expect(status('local'), 'local');
    service.protectedGroups.add('other');
    expect(status('other'), 'reconnect');
    service.snapshot = {'name': 'cache'};
    expect(status(), 'unverified');
    service.identity!['expires_at'] = '2000-01-01';
    expect(status(), 'reconnect');
  });
  test(
    'SY04-05 événements synchronisation, succès, erreur et reprise',
    () async {
      final observed = <String>[];
      final subscription = service.syncChanges.listen(
        (_) => observed.add(status()),
      );
      service.gate = Completer<void>();
      final work = service.synchronize();
      await Future<void>.delayed(Duration.zero);
      expect(status(), 'syncing');
      service.gate!.complete();
      await work;
      await Future<void>.delayed(Duration.zero);
      expect(status(), 'upToDate');
      service.gate = null;
      service.failure = StateError('Network');
      await expectLater(service.synchronize(), throwsStateError);
      await Future<void>.delayed(Duration.zero);
      expect(status(), 'retry');
      service.failure = null;
      await service.synchronize();
      expect(status(), 'upToDate');
      await Future<void>.delayed(Duration.zero);
      expect(
        observed,
        containsAllInOrder([
          'syncing',
          'upToDate',
          'syncing',
          'retry',
          'syncing',
          'upToDate',
        ]),
      );
      await subscription.cancel();
    },
  );
  for (final state in ['pending', 'blocked', 'rejected', 'conflict']) {
    test('SY06 $state ne produit pas un faux succès', () async {
      await event(state);
      // Restore persisted outbox state, including refusals not yet retried.
      await service.load();
      if (state == 'pending') {
        await service.synchronize();
        expect(status(), 'upToDate');
      } else {
        await service.synchronize();
        expect(status(), 'review');
      }
    });
  }
  test('SY07 autres groupes et acteurs isolés', () async {
    await event('rejected', group: 'other');
    await event('blocked', actor: 'other');
    await service.synchronize();
    expect(status(), 'upToDate');
    expect(status('other'), 'local');
  });
  test('SY08 double appel et déconnexion pendant requête', () async {
    service.gate = Completer<void>();
    final work = service.synchronize();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await service.synchronize();
    expect(service.gets, 1);
    await service.disconnect();
    expect(status(), 'reconnect');
    service.gate!.complete();
    await work;
    expect(status(), 'reconnect');
  });
  test('SY08 changement de compte invalide le dernier succès', () async {
    await service.synchronize();
    expect(status(), 'upToDate');
    service.identity!['account'] = {
      'id': 'b',
      'roles': ['ADMIN'],
    };
    expect(status(), 'unverified');
    service.identity!['group_id'] = 'other';
    expect(status('other'), 'unverified');
  });
  test('SY06 enqueue retire immédiatement le succès', () async {
    await service.synchronize();
    expect(status(), 'upToDate');
    await service.enqueue(db, 'g', 'sport', 's', {
      'session': {'played_at': '2026-12-15'},
    });
    expect(status(), 'pending');
  });
}
