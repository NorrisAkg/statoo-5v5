enum FormOutcome {
  win,
  draw,
  loss;

  String get shortLabel => switch (this) {
    FormOutcome.win => 'V',
    FormOutcome.draw => 'N',
    FormOutcome.loss => 'D',
  };

  String get semanticLabel => switch (this) {
    FormOutcome.win => 'Victoire',
    FormOutcome.draw => 'Nul',
    FormOutcome.loss => 'Défaite',
  };

  int get points => switch (this) {
    FormOutcome.win => 3,
    FormOutcome.draw => 1,
    FormOutcome.loss => 0,
  };
}

class RankedParticipationRow {
  const RankedParticipationRow({
    required this.sessionId,
    required this.playedAt,
    required this.playerId,
    required this.playerName,
    required this.outcome,
  });

  final String sessionId;
  final DateTime playedAt;
  final String playerId;
  final String playerName;
  final FormOutcome outcome;
}

class PlayerFormInfo {
  const PlayerFormInfo({
    required this.recent,
    this.rankDelta,
  });

  final List<FormOutcome> recent;
  final int? rankDelta;
}

/// Computes each player's last 5 ranked outcomes and rank movement compared to
/// the standings just before the most recent closed ranked session.
Map<String, PlayerFormInfo> computePlayerForms(
  List<RankedParticipationRow> rows, {
  int maxRecent = 5,
}) {
  if (rows.isEmpty) return const {};

  final sorted = List<RankedParticipationRow>.from(rows)
    ..sort((a, b) {
      final dateCmp = a.playedAt.compareTo(b.playedAt);
      if (dateCmp != 0) return dateCmp;
      return a.sessionId.compareTo(b.sessionId);
    });

  // Identify distinct sessions in chronological order
  final sessionOrder = <String>[];
  final seenSessions = <String>{};
  for (final r in sorted) {
    if (seenSessions.add(r.sessionId)) {
      sessionOrder.add(r.sessionId);
    }
  }
  final latestSessionId = sessionOrder.last;

  final currentRanks = _computeRanks(sorted);
  final previousRanks = sessionOrder.length >= 2
      ? _computeRanks(
          sorted.where((r) => r.sessionId != latestSessionId).toList(),
        )
      : const <String, int>{};

  final outcomesByPlayer = <String, List<FormOutcome>>{};
  for (final r in sorted) {
    (outcomesByPlayer[r.playerId] ??= []).add(r.outcome);
  }

  return {
    for (final entry in outcomesByPlayer.entries)
      entry.key: PlayerFormInfo(
        recent: entry.value.length > maxRecent
            ? entry.value.sublist(entry.value.length - maxRecent)
            : entry.value,
        rankDelta: (previousRanks.containsKey(entry.key) &&
                currentRanks.containsKey(entry.key))
            ? previousRanks[entry.key]! - currentRanks[entry.key]!
            : null,
      ),
  };
}

class _RankAcc {
  _RankAcc(this.playerId, this.name);
  final String playerId;
  final String name;
  int points = 0;
  int wins = 0;
  int matches = 0;
}

Map<String, int> _computeRanks(List<RankedParticipationRow> rows) {
  final acc = <String, _RankAcc>{};
  for (final r in rows) {
    final a = acc.putIfAbsent(r.playerId, () => _RankAcc(r.playerId, r.playerName));
    a.points += r.outcome.points;
    if (r.outcome == FormOutcome.win) a.wins++;
    a.matches++;
  }
  final list = acc.values.toList()
    ..sort((a, b) {
      final ptCmp = b.points.compareTo(a.points);
      if (ptCmp != 0) return ptCmp;
      final winCmp = b.wins.compareTo(a.wins);
      if (winCmp != 0) return winCmp;
      final mCmp = b.matches.compareTo(a.matches);
      if (mCmp != 0) return mCmp;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  return {
    for (var i = 0; i < list.length; i++) list[i].playerId: i + 1,
  };
}
