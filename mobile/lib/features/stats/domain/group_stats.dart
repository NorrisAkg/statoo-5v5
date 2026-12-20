import 'group_records.dart';
import 'group_totals.dart';

class StatsSession {
  const StatsSession({
    required this.id,
    required this.playedAt,
    this.isRanked = true,
    this.isTournament = false,
    this.isClosed = true,
    this.scoreA,
    this.scoreB,
    this.unassignedA = 0,
    this.unassignedB = 0,
    this.unassignedC = 0,
    this.result,
  });
  final String id;
  final DateTime playedAt;
  final bool isRanked;
  final bool isTournament;
  final bool isClosed;
  final int? scoreA;
  final int? scoreB;
  final int unassignedA;
  final int unassignedB;
  final int unassignedC;
  final String? result;
}

class StatsParticipation {
  const StatsParticipation({
    required this.playerId,
    required this.playerName,
    required this.sessionId,
    required this.team,
    this.goals = 0,
    this.assists = 0,
    this.yellowCards = 0,
    this.redCards = 0,
  });
  final String playerId;
  final String playerName;
  final String sessionId;
  final String team;
  final int goals;
  final int assists;
  final int yellowCards;
  final int redCards;
}

class GroupStats {
  const GroupStats({
    this.totals = const GroupTotals.empty(),
    this.mobilizedPlayers = 0,
    this.averageAttendance,
    this.assistedPercent,
    this.goalsKnown = true,
    this.sessionsToCheck = 0,
    this.invalidParticipations = 0,
    this.classicSessions = 0,
    this.tournamentSessions = 0,
    this.unassignedGoals = 0,
    this.records = const [],
  });
  factory GroupStats.empty() => const GroupStats();
  factory GroupStats.calculate({
    required List<StatsSession> sessions,
    required List<StatsParticipation> participations,
    required int activePlayers,
    required int totalPlayers,
    int invalidParticipations = 0,
  }) {
    final closed = {for (final s in sessions.where((s) => s.isClosed)) s.id: s};
    final parts = <String, List<StatsParticipation>>{};
    final identities = <String>{};
    final seen = <String, Set<String>>{};
    final bad = <String>{};
    var invalid = invalidParticipations;
    for (final p in participations) {
      final session = closed[p.sessionId];
      if (session == null) continue;
      if ([p.goals, p.assists, p.yellowCards, p.redCards].any((n) => n < 0)) {
        throw const FormatException('Statistique négative.');
      }
      if (!seen.putIfAbsent(p.sessionId, () => {}).add(p.playerId)) {
        throw const FormatException('Participation en double.');
      }
      if (!(session.isTournament ? ['A', 'B', 'C'] : ['A', 'B']).contains(
        p.team,
      )) {
        invalid++;
        bad.add(session.id);
        continue;
      }
      parts.putIfAbsent(p.sessionId, () => []).add(p);
      identities.add(p.playerId);
    }
    var goals = 0;
    var playerGoals = 0;
    var assists = 0;
    var yellow = 0;
    var red = 0;
    var unassigned = 0;
    var classic = 0;
    var tournaments = 0;
    var attendance = 0;
    var known = true;
    var assistsValid = true;
    final invalidAssistSessions = <String>{};
    final recordParts = <ParticipationRecordRow>[];
    for (final session in closed.values) {
      if ([
        session.unassignedA,
        session.unassignedB,
        session.unassignedC,
        if (session.scoreA != null) session.scoreA!,
        if (session.scoreB != null) session.scoreB!,
      ].any((n) => n < 0)) {
        throw const FormatException('Score négatif.');
      }
      final sessionParts = parts[session.id] ?? [];
      final assigned = {'A': 0, 'B': 0, 'C': 0};
      final teamAssists = {'A': 0, 'B': 0, 'C': 0};
      var localAssists = 0;
      for (final p in sessionParts) {
        assigned[p.team] = assigned[p.team]! + p.goals;
        playerGoals += p.goals;
        assists += p.assists;
        localAssists += p.assists;
        teamAssists[p.team] = teamAssists[p.team]! + p.assists;
        yellow += p.yellowCards;
        red += p.redCards;
        recordParts.add(
          ParticipationRecordRow(
            playerId: p.playerId,
            playerName: p.playerName,
            sessionId: p.sessionId,
            team: p.team,
            assists: p.assists,
            isDraw: false,
          ),
        );
      }
      attendance += sessionParts.length;
      final explicit =
          session.unassignedA + session.unassignedB + session.unassignedC;
      unassigned += explicit;
      if (explicit > 0) bad.add(session.id);
      int? localGoals;
      if (session.isTournament) {
        tournaments++;
        localGoals = assigned.values.fold<int>(0, (a, b) => a + b) + explicit;
      } else {
        classic++;
        if (session.scoreA == null || session.scoreB == null) {
          known = false;
          bad.add(session.id);
        } else {
          localGoals = session.scoreA! + session.scoreB!;
          if (session.scoreA != assigned['A']! + session.unassignedA ||
              session.scoreB != assigned['B']! + session.unassignedB ||
              assigned['C'] != 0 ||
              session.unassignedC != 0) {
            bad.add(session.id);
          }
        }
      }
      // Match closeBlockers: assists concern attributed goals, and a player
      // cannot assist their own goals. Unassigned goals never justify assists.
      final invalidAssists =
          assigned.entries.any((e) => teamAssists[e.key]! > e.value) ||
          sessionParts.any((p) => p.goals + p.assists > assigned[p.team]!);
      if (invalidAssists) {
        assistsValid = false;
        invalidAssistSessions.add(session.id);
        bad.add(session.id);
      }
      if (localGoals != null) {
        goals += localGoals;
        if (localAssists > localGoals) {
          assistsValid = false;
          bad.add(session.id);
          invalidAssistSessions.add(session.id);
        }
      }
    }
    final count = closed.length;
    final totals = GroupTotals(
      totalSessions: count,
      rankedSessions: closed.values.where((s) => s.isRanked).length,
      friendlySessions: closed.values.where((s) => !s.isRanked).length,
      totalPlayers: totalPlayers,
      activePlayers: activePlayers,
      totalGoals: goals,
      avgGoalsPerSession: count == 0 ? 0 : goals / count,
      totalAssists: assists,
      totalYellowCards: yellow,
      totalRedCards: red,
      totalPlayerGoals: playerGoals,
      unassignedGoalsDifference: goals > playerGoals ? goals - playerGoals : 0,
    );
    return GroupStats(
      totals: totals,
      mobilizedPlayers: identities.length,
      averageAttendance: count == 0 ? null : attendance / count,
      assistedPercent: known && assistsValid && invalid == 0 && goals > 0
          ? assists / goals * 100
          : null,
      goalsKnown: known,
      sessionsToCheck: bad.length,
      invalidParticipations: invalid,
      classicSessions: classic,
      tournamentSessions: tournaments,
      unassignedGoals: unassigned,
      records: computeGroupRecords(
        invalidAssistSessions: invalidAssistSessions,
        sessions: [
          for (final s in closed.values)
            ClosedSessionRecordRow(
              sessionId: s.id,
              playedAt: s.playedAt,
              isRanked: s.isRanked,
              isTournament: s.isTournament,
              scoreA: s.scoreA,
              scoreB: s.scoreB,
              result: s.result,
            ),
        ],
        participations: recordParts,
      ),
    );
  }
  final GroupTotals totals;
  final int mobilizedPlayers;
  final int sessionsToCheck;
  final int invalidParticipations;
  final int classicSessions;
  final int tournamentSessions;
  final int unassignedGoals;
  final double? averageAttendance;
  final double? assistedPercent;
  final bool goalsKnown;
  final List<FunRecord> records;
  bool get integrityVerified =>
      classicSessions > 0 &&
      goalsKnown &&
      sessionsToCheck == 0 &&
      invalidParticipations == 0;
}
