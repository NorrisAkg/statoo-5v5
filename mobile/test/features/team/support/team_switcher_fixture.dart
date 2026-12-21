import 'dart:async';

import 'package:statoo/features/team/data/team_repository.dart';
import 'package:statoo/features/team/domain/team_info.dart';

const switcherShared = TeamInfo(
  id: '12345678',
  name: 'Five du mercredi',
  shortName: 'Le Five',
  location: 'Terrain municipal',
);
const switcherLocal = TeamInfo(
  id: 'local-b',
  name: 'Futsal entreprise',
  format: '7v7',
);
const switcherThird = TeamInfo(id: '87654321', name: 'Autre groupe partagé');

class SwitcherRepository implements TeamRepository {
  List<TeamInfo> teams = [switcherShared, switcherLocal];
  String? active = switcherShared.id;
  final writes = <String>[];
  final reads = <String>[];
  final countsRead = <String>[];
  bool failRead = false;
  bool failWrite = false;
  bool failList = false;
  bool failCounts = false;
  Completer<void>? writeGate;
  final writeGates = <String, Completer<void>>{};
  final failWriteFor = <String>{};
  Completer<TeamInfo?>? readGate;
  Completer<List<TeamInfo>>? listGate;
  @override
  Future<List<TeamInfo>> getAllTeams() async {
    if (failList) throw StateError('PRIVATE database detail');
    if (listGate != null) return await listGate!.future;
    return List.of(teams);
  }

  @override
  Future<TeamInfo?> getTeamById(String id) async {
    reads.add(id);
    if (id == switcherLocal.id) {
      if (failRead) throw StateError('PRIVATE query');
      if (readGate != null) return await readGate!.future;
    }
    return teams.where((t) => t.id == id).firstOrNull;
  }

  @override
  Future<TeamInfo?> getActiveTeam() => getTeamById(active ?? '');
  @override
  Future<String?> getActiveTeamId() async => active;
  @override
  Future<void> setActiveTeamId(String id) async {
    writes.add(id);
    await (writeGates[id]?.future ?? writeGate?.future);
    if (failWrite || failWriteFor.contains(id)) {
      throw StateError('PRIVATE disk detail');
    }
    active = id;
  }

  @override
  Future<Map<String, int>> getTeamCounts(String id) async {
    countsRead.add(id);
    if (failCounts) throw StateError('PRIVATE counts');
    return id == switcherShared.id
        ? {'players': 5, 'sessions': 2}
        : {'players': 1, 'sessions': 0};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError(
    'Unexpected repository operation: ${invocation.memberName}',
  );
}
