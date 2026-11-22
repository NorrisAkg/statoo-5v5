import 'package:flutter_test/flutter_test.dart';

import 'package:statoo/features/ranking/domain/mvp_weights.dart';
import 'package:statoo/features/sessions/domain/match_mvp.dart';
import 'package:statoo/features/sessions/domain/participation.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';

SessionParticipantDetail _participant({
  required String id,
  required String name,
  required Team team,
  int goals = 0,
  int assists = 0,
  int yellowCards = 0,
  int redCards = 0,
}) {
  return SessionParticipantDetail(
    participation: Participation(
      id: 'part-$id',
      sessionId: 's1',
      playerId: id,
      team: team,
      goals: goals,
      assists: assists,
      yellowCards: yellowCards,
      redCards: redCards,
    ),
    playerName: name,
  );
}

void main() {
  group('computeMatchMvps', () {
    test('retourne une liste vide si aucun participant', () {
      final session = Session(
        id: 's1',
        playedAt: DateTime.utc(2026, 11, 22),
        status: SessionStatus.closed,
        scoreA: 3,
        scoreB: 1,
        result: MatchResult.teamA,
      );
      expect(computeMatchMvps(session, const []), isEmpty);
    });

    test('élit le meilleur joueur d’une séance classique 2 équipes selon MvpCalculator', () {
      final session = Session(
        id: 's1',
        playedAt: DateTime.utc(2026, 11, 22),
        status: SessionStatus.closed,
        scoreA: 3,
        scoreB: 1,
        result: MatchResult.teamA,
      );
      final participants = [
        _participant(id: 'p1', name: 'Lucas', team: Team.a, goals: 2, assists: 1), // 10 + 4 + 1 = 15
        _participant(id: 'p2', name: 'Karim', team: Team.a, goals: 1, assists: 0), // 10 + 2 = 12
        _participant(id: 'p3', name: 'Mehdi', team: Team.b, goals: 1, assists: 0), // 0 + 2 = 2
      ];

      final mvps = computeMatchMvps(session, participants);
      expect(mvps, hasLength(1));
      expect(mvps.single.playerId, 'p1');
      expect(mvps.single.displayName, 'Lucas');
      expect(mvps.single.score, 15.0);
      expect(mvps.single.goals, 2);
      expect(mvps.single.assists, 1);
    });

    test('départage par buts puis passes puis cartons, et retourne des co-MVP en cas d’égalité parfaite', () {
      final session = Session(
        id: 's1',
        playedAt: DateTime.utc(2026, 11, 22),
        status: SessionStatus.closed,
        scoreA: 2,
        scoreB: 2,
        result: MatchResult.draw,
      );
      // Score identique (3 + 2 = 5) mais p1 a 1 but vs p2 a 2 passes -> p1 gagne au nombre de buts
      final byGoals = computeMatchMvps(session, [
        _participant(id: 'p1', name: 'Alice', team: Team.a, goals: 1),
        _participant(id: 'p2', name: 'Bob', team: Team.b, assists: 2),
      ]);
      expect(byGoals.map((m) => m.playerId), ['p1']);

      // Égalité parfaite -> co-MVP triés alphabétiquement
      final coMvps = computeMatchMvps(session, [
        _participant(id: 'p2', name: 'Yassine', team: Team.b, goals: 1, assists: 1),
        _participant(id: 'p1', name: 'Amine', team: Team.a, goals: 1, assists: 1),
      ]);
      expect(coMvps.map((m) => m.displayName), ['Amine', 'Yassine']);
    });

    test('calcule correctement le MOTM sur un tournoi 3 équipes (vainqueur unique et égalité)', () {
      final session = Session(
        id: 's-t3',
        playedAt: DateTime.utc(2026, 11, 22),
        status: SessionStatus.closed,
        sessionType: SessionType.tournament3,
        winsA: 1,
        winsB: 3,
        winsC: 0,
        result: MatchResult.teamB,
      );
      final participants = [
        _participant(id: 'p1', name: 'Lucas', team: Team.a, goals: 2), // loss: 0 + 4 = 4
        _participant(id: 'p2', name: 'Sofiane', team: Team.b, goals: 1, assists: 1), // win: 10 + 3 = 13
        _participant(id: 'p3', name: 'Hugo', team: Team.c, goals: 3), // loss: 0 + 6 = 6
      ];

      final mvps = computeMatchMvps(session, participants);
      expect(mvps.single.playerId, 'p2');
      expect(mvps.single.score, 13.0);
    });

    test('respecte des poids MvpWeights personnalisés', () {
      final session = Session(
        id: 's1',
        playedAt: DateTime.utc(2026, 11, 22),
        status: SessionStatus.closed,
        scoreA: 2,
        scoreB: 0,
        result: MatchResult.teamA,
      );
      const customWeights = MvpWeights(
        win: 5,
        draw: 2,
        loss: 0,
        goal: 1,
        assist: 4,
        yellowCard: 0.5,
        redCard: 1,
      );
      final mvps = computeMatchMvps(
        session,
        [
          _participant(id: 'p1', name: 'Buteur', team: Team.a, goals: 2), // 5 + 2 = 7
          _participant(id: 'p2', name: 'Passeur', team: Team.a, assists: 2), // 5 + 8 = 13
        ],
        weights: customWeights,
      );
      expect(mvps.single.playerId, 'p2');
      expect(mvps.single.score, 13.0);
    });
  });
}
