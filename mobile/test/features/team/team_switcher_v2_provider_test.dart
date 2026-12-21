import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:statoo/features/team/application/team_provider.dart';
import 'package:statoo/features/team/domain/team_info.dart';

import 'support/team_switcher_fixture.dart';

void main() {
  ProviderContainer mount(SwitcherRepository repo) => ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      teamRepositoryProvider.overrideWithValue(repo),
      activeTeamIdProvider.overrideWith(
        () => ActiveTeamIdNotifier(initialValue: switcherShared.id),
      ),
    ],
  );
  test('SWP01 persister avant publication de la sélection', () async {
    final repo = SwitcherRepository()..writeGate = Completer<void>();
    final c = mount(repo);
    addTearDown(c.dispose);
    await c.read(teamInfoProvider.future);
    final pending = c
        .read(teamInfoProvider.notifier)
        .switchTeam(switcherLocal.id);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(activeTeamIdProvider), switcherShared.id);
    expect(repo.active, switcherShared.id);
    repo.writeGate!.complete();
    await pending;
    expect(c.read(activeTeamIdProvider), switcherLocal.id);
    expect((await c.read(teamInfoProvider.future))?.id, switcherLocal.id);
    expect(repo.writes, [switcherLocal.id]);
  });
  for (final error in ['missing', 'read', 'write']) {
    test('SWP02 erreur $error conservée et réessai possible', () async {
      final repo = SwitcherRepository();
      final c = mount(repo);
      addTearDown(c.dispose);
      await c.read(teamInfoProvider.future);
      if (error == 'missing') repo.teams.remove(switcherLocal);
      if (error == 'read') repo.failRead = true;
      if (error == 'write') repo.failWrite = true;
      await expectLater(
        c.read(teamInfoProvider.notifier).switchTeam(switcherLocal.id),
        throwsA(isA<StateError>()),
      );
      expect(c.read(activeTeamIdProvider), switcherShared.id);
      expect((await c.read(teamInfoProvider.future))?.id, switcherShared.id);
      expect(repo.active, switcherShared.id);
      if (error != 'write') expect(repo.writes, isEmpty);
      repo
        ..failRead = false
        ..failWrite = false;
      if (error == 'missing') repo.teams.add(switcherLocal);
      await c.read(teamInfoProvider.notifier).switchTeam(switcherLocal.id);
      expect(c.read(activeTeamIdProvider), switcherLocal.id);
    });
  }
  test('SWP03 double demande : une seule écriture et premier choix', () async {
    final repo = SwitcherRepository()
      ..writeGate = Completer<void>()
      ..teams.add(switcherThird);
    final c = mount(repo);
    addTearDown(c.dispose);
    await c.read(teamInfoProvider.future);
    final notifier = c.read(teamInfoProvider.notifier);
    final first = notifier.switchTeam(switcherLocal.id);
    final second = notifier.switchTeam(switcherThird.id);
    await Future<void>.delayed(Duration.zero);
    expect(repo.writes, [switcherLocal.id]);
    repo.writeGate!.complete();
    await Future.wait([first, second]);
    expect(c.read(activeTeamIdProvider), switcherLocal.id);
  });
  test('SWP04 groupe déjà actif : aucune écriture', () async {
    final repo = SwitcherRepository();
    final c = mount(repo);
    addTearDown(c.dispose);
    await c.read(teamInfoProvider.future);
    await c.read(teamInfoProvider.notifier).switchTeam(switcherShared.id);
    expect(repo.writes, isEmpty);
  });
  test(
    'SWP05 fermeture du conteneur pendant lecture : aucune écriture tardive',
    () async {
      final repo = SwitcherRepository()..readGate = Completer();
      final c = mount(repo);
      await c.read(teamInfoProvider.future);
      final pending = c
          .read(teamInfoProvider.notifier)
          .switchTeam(switcherLocal.id);
      await Future<void>.delayed(Duration.zero);
      c.dispose();
      repo.readGate!.complete(switcherLocal);
      await expectLater(pending, completes);
      expect(repo.writes, isEmpty);
    },
  );
  for (final changedScope in [false, true]) {
    test('SWP06 réponse hors contexte rejetée changed=$changedScope', () async {
      final repo = SwitcherRepository()..readGate = Completer();
      final c = mount(repo);
      addTearDown(c.dispose);
      await c.read(teamInfoProvider.future);
      final pending = c
          .read(teamInfoProvider.notifier)
          .switchTeam(switcherLocal.id);
      final assertion = expectLater(pending, throwsA(isA<StateError>()));
      await Future<void>.delayed(Duration.zero);
      if (changedScope) {
        c.read(activeTeamIdProvider.notifier).state = switcherThird.id;
      }
      repo.readGate!.complete(changedScope ? switcherLocal : switcherThird);
      await assertion;
      expect(repo.writes, isEmpty);
      expect(
        c.read(activeTeamIdProvider),
        changedScope ? switcherThird.id : switcherShared.id,
      );
    });
  }
  test('SWP07 sélection directe plus récente pendant persistance : dernier choix conservé', () async {
    final gate = Completer<void>();
    final repo = SwitcherRepository()
      ..teams.add(switcherThird)
      ..writeGates[switcherLocal.id] = gate;
    final c = mount(repo);
    addTearDown(c.dispose);
    await c.read(teamInfoProvider.future);
    final first = c
        .read(teamInfoProvider.notifier)
        .switchTeam(switcherLocal.id);
    await Future<void>.delayed(Duration.zero);
    final latest = c
        .read(activeTeamIdProvider.notifier)
        .selectTeam(switcherThird.id);
    await Future<void>.delayed(Duration.zero);
    gate.complete();
    await Future.wait([first, latest]);
    expect(c.read(activeTeamIdProvider), switcherThird.id);
    expect(repo.active, switcherThird.id);
    expect((await c.read(teamInfoProvider.future))?.id, switcherThird.id);
    expect(repo.writes, [switcherLocal.id, switcherThird.id]);
  });
  test('SWP08 échec sélection en file : dernier succès conservé et file réutilisable', () async {
    final gate = Completer<void>();
    final repo = SwitcherRepository()
      ..teams.add(switcherThird)
      ..writeGates[switcherLocal.id] = gate
      ..failWriteFor.add(switcherThird.id);
    final c = mount(repo);
    addTearDown(c.dispose);
    await c.read(teamInfoProvider.future);
    final first = c
        .read(teamInfoProvider.notifier)
        .switchTeam(switcherLocal.id);
    await Future<void>.delayed(Duration.zero);
    final last = c
        .read(activeTeamIdProvider.notifier)
        .selectTeam(switcherThird.id);
    final error = expectLater(last, throwsA(isA<StateError>()));
    await Future<void>.delayed(Duration.zero);
    gate.complete();
    await first;
    await error;
    expect(c.read(activeTeamIdProvider), switcherLocal.id);
    expect(repo.active, switcherLocal.id);
    repo.failWriteFor.clear();
    await c.read(activeTeamIdProvider.notifier).selectTeam(switcherThird.id);
    expect(c.read(activeTeamIdProvider), switcherThird.id);
    expect(repo.active, switcherThird.id);
  });
  test(
    'SWP09 sélection directe publiée uniquement après persistance',
    () async {
      final gate = Completer<void>();
      final repo = SwitcherRepository()..writeGate = gate;
      final c = mount(repo);
      addTearDown(c.dispose);
      final pending = c
          .read(activeTeamIdProvider.notifier)
          .selectTeam(switcherLocal.id);
      await Future<void>.delayed(Duration.zero);
      expect(c.read(activeTeamIdProvider), switcherShared.id);
      gate.complete();
      await pending;
      expect(c.read(activeTeamIdProvider), switcherLocal.id);
    },
  );
  test('SWP10 disposal abandonne les sélections encore en file', () async {
    final gate = Completer<void>();
    final repo = SwitcherRepository()..writeGates[switcherLocal.id] = gate;
    final c = mount(repo);
    await c.read(teamInfoProvider.future);
    final first = c
        .read(teamInfoProvider.notifier)
        .switchTeam(switcherLocal.id);
    await Future<void>.delayed(Duration.zero);
    final next = c
        .read(activeTeamIdProvider.notifier)
        .selectTeam(switcherThird.id);
    await Future<void>.delayed(Duration.zero);
    c.dispose();
    gate.complete();
    await expectLater(Future.wait([first, next]), completes);
    expect(repo.writes, [switcherLocal.id]);
  });
  test(
    'SWP11 retour au groupe initial demandé pendant attente est respecté',
    () async {
      final gate = Completer<void>();
      final repo = SwitcherRepository()..writeGates[switcherLocal.id] = gate;
      final c = mount(repo);
      addTearDown(c.dispose);
      await c.read(teamInfoProvider.future);
      final first = c
          .read(teamInfoProvider.notifier)
          .switchTeam(switcherLocal.id);
      await Future<void>.delayed(Duration.zero);
      final next = c
          .read(activeTeamIdProvider.notifier)
          .selectTeam(switcherShared.id);
      await Future<void>.delayed(Duration.zero);
      gate.complete();
      await Future.wait([first, next]);
      expect(c.read(activeTeamIdProvider), switcherShared.id);
      expect(repo.active, switcherShared.id);
    },
  );
  test(
    'SWP12 sélection identique en file ne double pas la persistance',
    () async {
      final gate = Completer<void>();
      final repo = SwitcherRepository()..writeGates[switcherLocal.id] = gate;
      final c = mount(repo);
      addTearDown(c.dispose);
      await c.read(teamInfoProvider.future);
      final first = c
          .read(teamInfoProvider.notifier)
          .switchTeam(switcherLocal.id);
      await Future<void>.delayed(Duration.zero);
      final next = c
          .read(activeTeamIdProvider.notifier)
          .selectTeam(switcherLocal.id);
      await Future<void>.delayed(Duration.zero);
      gate.complete();
      await Future.wait([first, next]);
      expect(repo.writes, [switcherLocal.id]);
      expect(c.read(activeTeamIdProvider), switcherLocal.id);
    },
  );
  test(
    'SWP13 choix récent pendant lecture et persistance reste le dernier',
    () async {
      final read = Completer<TeamInfo?>();
      final write = Completer<void>();
      final repo = SwitcherRepository()
        ..teams.add(switcherThird)
        ..readGate = read
        ..writeGates[switcherThird.id] = write;
      final c = mount(repo);
      addTearDown(c.dispose);
      await c.read(teamInfoProvider.future);
      final first = c
          .read(teamInfoProvider.notifier)
          .switchTeam(switcherLocal.id);
      await Future<void>.delayed(Duration.zero);
      final latest = c
          .read(activeTeamIdProvider.notifier)
          .selectTeam(switcherThird.id);
      await Future<void>.delayed(Duration.zero);
      read.complete(switcherLocal);
      await Future<void>.delayed(Duration.zero);
      write.complete();
      await Future.wait([first, latest]);
      expect(c.read(activeTeamIdProvider), switcherThird.id);
      expect(repo.active, switcherThird.id);
      expect((await c.read(teamInfoProvider.future))?.id, switcherThird.id);
      expect(repo.writes, [switcherLocal.id, switcherThird.id]);
    },
  );
}
