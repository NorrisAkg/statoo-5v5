import 'dart:math' as math;

import '../../ranking/domain/mvp_calculator.dart';
import '../../ranking/domain/mvp_weights.dart';
import 'participation.dart';
import 'session.dart';
import 'session_summary.dart';

class MatchMvp {
  const MatchMvp({
    required this.playerId,
    required this.displayName,
    required this.team,
    required this.score,
    required this.goals,
    required this.assists,
    required this.yellowCards,
    required this.redCards,
  });

  final String playerId;
  final String displayName;
  final Team team;
  final double score;
  final int goals;
  final int assists;
  final int yellowCards;
  final int redCards;

  String get formattedScore {
    if (score == score.truncateToDouble()) {
      return '${score.toInt()} pts';
    }
    return '${score.toStringAsFixed(1)} pts';
  }
}

/// Computes the Man of the Match (or co-MVPs on an exact tie) for a single
/// session using [MvpCalculator.calculateMatchScore].
List<MatchMvp> computeMatchMvps(
  Session session,
  List<SessionParticipantDetail> participants, {
  MvpWeights weights = MvpWeights.defaults,
}) {
  if (participants.isEmpty) return const [];

  final outcomeByTeam = _teamOutcomes(session);
  final scored = participants.map((detail) {
    final p = detail.participation;
    final outcome = outcomeByTeam[p.team] ?? _TeamOutcome.loss;
    final score = MvpCalculator.calculateMatchScore(
      isWin: outcome == _TeamOutcome.win,
      isDraw: outcome == _TeamOutcome.draw,
      goals: p.goals,
      assists: p.assists,
      yellowCards: p.yellowCards,
      redCards: p.redCards,
      weights: weights,
    );
    return MatchMvp(
      playerId: p.playerId,
      displayName: detail.displayName,
      team: p.team,
      score: score,
      goals: p.goals,
      assists: p.assists,
      yellowCards: p.yellowCards,
      redCards: p.redCards,
    );
  }).toList();

  scored.sort((a, b) {
    final scoreCmp = b.score.compareTo(a.score);
    if (scoreCmp != 0) return scoreCmp;
    final goalsCmp = b.goals.compareTo(a.goals);
    if (goalsCmp != 0) return goalsCmp;
    final assistsCmp = b.assists.compareTo(a.assists);
    if (assistsCmp != 0) return assistsCmp;
    final cardsCmp =
        (a.yellowCards + a.redCards).compareTo(b.yellowCards + b.redCards);
    if (cardsCmp != 0) return cardsCmp;
    return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
  });

  final best = scored.first;
  return scored
      .where(
        (entry) =>
            entry.score == best.score &&
            entry.goals == best.goals &&
            entry.assists == best.assists &&
            (entry.yellowCards + entry.redCards) ==
                (best.yellowCards + best.redCards),
      )
      .toList();
}

enum _TeamOutcome { win, draw, loss }

Map<Team, _TeamOutcome> _teamOutcomes(Session session) {
  if (session.sessionType == SessionType.tournament3) {
    final wins = {
      Team.a: session.winsA,
      Team.b: session.winsB,
      Team.c: session.winsC,
    };
    final maxWins = wins.values.reduce(math.max);
    if (maxWins <= 0) {
      return {
        Team.a: _TeamOutcome.draw,
        Team.b: _TeamOutcome.draw,
        Team.c: _TeamOutcome.draw,
      };
    }
    final leaders = wins.entries
        .where((e) => e.value == maxWins)
        .map((e) => e.key)
        .toSet();
    final leaderOutcome =
        leaders.length == 1 ? _TeamOutcome.win : _TeamOutcome.draw;
    return {
      for (final team in Team.values)
        team: leaders.contains(team) ? leaderOutcome : _TeamOutcome.loss,
    };
  }

  final scoreA = session.scoreA;
  final scoreB = session.scoreB;
  if (scoreA == null || scoreB == null) {
    return switch (session.result) {
      MatchResult.teamA => {Team.a: _TeamOutcome.win, Team.b: _TeamOutcome.loss},
      MatchResult.teamB => {Team.a: _TeamOutcome.loss, Team.b: _TeamOutcome.win},
      MatchResult.draw => {
          Team.a: _TeamOutcome.draw,
          Team.b: _TeamOutcome.draw,
        },
      _ => {Team.a: _TeamOutcome.draw, Team.b: _TeamOutcome.draw},
    };
  }
  if (scoreA > scoreB) {
    return {Team.a: _TeamOutcome.win, Team.b: _TeamOutcome.loss};
  }
  if (scoreB > scoreA) {
    return {Team.a: _TeamOutcome.loss, Team.b: _TeamOutcome.win};
  }
  return {Team.a: _TeamOutcome.draw, Team.b: _TeamOutcome.draw};
}
