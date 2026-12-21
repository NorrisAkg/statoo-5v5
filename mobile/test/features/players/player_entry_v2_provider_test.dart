import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/players/domain/player.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/team/application/team_provider.dart';

import 'support/player_entry_fixture.dart';

void main() {
  ProviderContainer mount(
    EntryRepository repo,
    EntryService service, {
    String? group = 'a',
    List<Override> extras = const [],
  }) => ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      playersRepositoryProvider.overrideWithValue(repo),
      sharedServiceProvider.overrideWithValue(service),
      activeTeamIdProvider.overrideWith(
        () => ActiveTeamIdNotifier(initialValue: group),
      ),
      ...extras,
    ],
  );
  test('PEP01 création scopée et compteurs réellement invalidés', () async {
    final repo = EntryRepository();
    final service = EntryService();
    addTearDown(service.dispose);
    var reads = 0;
    final counter = teamCountsProvider('a');
    final c = mount(
      repo,
      service,
      extras: [
        counter.overrideWith((ref) async {
          reads++;
          return {
            'players': repo.players.where((p) => p.teamId == 'a').length,
            'sessions': 0,
          };
        }),
      ],
    );
    addTearDown(c.dispose);
    await c.read(playersListProvider.future);
    expect((await c.read(counter.future))['players'], 0);
    await c.read(playersListProvider.notifier).addPlayer(name: 'Alice');
    expect(repo.created.single.group, 'a');
    expect(service.checks, ['a:members']);
    expect((await c.read(counter.future))['players'], 1);
    expect(reads, 2);
  });
  test('PEP02 groupe absent : aucune permission ni écriture', () async {
    final repo = EntryRepository();
    final service = EntryService();
    addTearDown(service.dispose);
    final c = mount(repo, service, group: null);
    addTearDown(c.dispose);
    await c.read(playersListProvider.future);
    await expectLater(
      c.read(playersListProvider.notifier).addPlayer(name: 'Alice'),
      throwsA(isA<StateError>()),
    );
    expect(repo.created, isEmpty);
    expect(service.checks, isEmpty);
  });
  for (final change in ['group', 'account', 'token', 'role']) {
    test(
      'PEP03 contexte $change perdu pendant permission : aucune écriture',
      () async {
        final repo = EntryRepository();
        final service = EntryService()
          ..permissionGate = Completer<void>()
          ..protectedGroups.add('a')
          ..identity = {
            'group_id': 'a',
            'expires_at': '2099-01-01T00:00:00Z',
            'account': {
              'id': 'one',
              'roles': ['ADMIN'],
            },
          };
        addTearDown(service.dispose);
        final c = mount(repo, service);
        addTearDown(c.dispose);
        await c.read(playersListProvider.future);
        final pending = c
            .read(playersListProvider.notifier)
            .addPlayer(name: 'Alice');
        final error = expectLater(pending, throwsA(isA<StateError>()));
        await Future<void>.delayed(Duration.zero);
        if (change == 'group') {
          c.read(activeTeamIdProvider.notifier).state = 'b';
        }
        if (change == 'account') {
          service.identity = {
            ...service.identity!,
            'account': {
              'id': 'two',
              'roles': ['ADMIN'],
            },
          };
        }
        if (change == 'token') service.token = 'new-token';
        if (change == 'role') {
          (service.identity!['account'] as Map)['roles'] = ['MEMBER'];
        }
        service.permissionGate!.complete();
        await error;
        expect(repo.created, isEmpty);
      },
    );
  }
  test(
    'PEP04 écriture déjà engagée ne contamine pas le groupe suivant',
    () async {
      final repo = EntryRepository()
        ..createGate = Completer<void>()
        ..players.add(entryPlayer('bob', 'b', 'Bob'));
      final service = EntryService();
      addTearDown(service.dispose);
      final c = mount(repo, service);
      addTearDown(c.dispose);
      await c.read(playersListProvider.future);
      final notifier = c.read(playersListProvider.notifier);
      final pending = notifier.addPlayer(name: 'Alice');
      await Future<void>.delayed(Duration.zero);
      c.read(activeTeamIdProvider.notifier).state = 'b';
      await c.read(playersListProvider.future);
      final emitted = <List<Player>>[];
      final sub = c.listen(playersListProvider, (_, next) {
        if (next.hasValue) emitted.add(next.value!);
      });
      addTearDown(sub.close);
      repo.createGate!.complete();
      final p = await pending;
      await c.read(playersListProvider.future);
      expect(p.teamId, 'a');
      expect(repo.created.single.group, 'a');
      expect(emitted.expand((e) => e).every((p) => p.teamId == 'b'), isTrue);
      expect(
        c.read(playersListProvider).value!.every((p) => p.teamId == 'b'),
        isTrue,
      );
    },
  );
  for (final phase in ['permission', 'create']) {
    test(
      'PEP05 disposal pendant $phase sans mutation Riverpod tardive',
      () async {
        final repo = EntryRepository();
        final service = EntryService();
        addTearDown(service.dispose);
        if (phase == 'permission') {
          service.permissionGate = Completer();
        } else {
          repo.createGate = Completer();
        }
        final c = mount(repo, service);
        await c.read(playersListProvider.future);
        final pending = c
            .read(playersListProvider.notifier)
            .addPlayer(name: 'Alice');
        final assertion = expectLater(
          pending,
          phase == 'permission' ? throwsA(isA<StateError>()) : completes,
        );
        await Future<void>.delayed(Duration.zero);
        c.dispose();
        service.permissionGate?.complete();
        repo.createGate?.complete();
        await assertion;
        expect(repo.created.length, phase == 'permission' ? 0 : 1);
      },
    );
  }
  test(
    'PEP06 erreur de persistance puis réessai sans ajout optimiste fictif',
    () async {
      final repo = EntryRepository()..failCreate = true;
      final service = EntryService();
      addTearDown(service.dispose);
      final c = mount(repo, service);
      addTearDown(c.dispose);
      await c.read(playersListProvider.future);
      await expectLater(
        c.read(playersListProvider.notifier).addPlayer(name: 'Alice'),
        throwsA(anything),
      );
      expect(c.read(playersListProvider).value, isEmpty);
      repo.failCreate = false;
      await c.read(playersListProvider.notifier).addPlayer(name: 'Alice');
      expect((await c.read(playersListProvider.future)).single.teamId, 'a');
    },
  );
}
