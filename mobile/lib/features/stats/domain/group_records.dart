enum FunRecordKind {
  wildestMatch,
  biggestWin,
  drawKing,
  topMatchAssists,
  unbeaten,
  closeGames,
}

class FunRecord {
  const FunRecord({
    required this.kind,
    required this.title,
    required this.value,
    required this.subtitle,
    this.sessionId,
    this.playedAt,
  });

  final FunRecordKind kind;
  final String title;
  final String value;
  final String subtitle;
  final String? sessionId;
  final DateTime? playedAt;
}

class ClosedSessionRecordRow {
  const ClosedSessionRecordRow({
    required this.sessionId,
    required this.playedAt,
    required this.isRanked,
    this.scoreA,
    this.scoreB,
    this.result,
    this.isTournament = false,
  });
  final String sessionId;
  final DateTime playedAt;
  final bool isRanked;
  final bool isTournament;
  final int? scoreA;
  final int? scoreB;
  final String? result;
}

class ParticipationRecordRow {
  const ParticipationRecordRow({
    required this.playerName,
    required this.sessionId,
    required this.assists,
    required this.isDraw,
    this.playerId = '',
    this.team = '',
  });
  final String playerName;
  final String sessionId;
  final String playerId;
  final String team;
  final int assists;
  final bool isDraw;
  String get identity => playerId.isEmpty ? playerName : playerId;
}

String? _outcome(ClosedSessionRecordRow s, String team) {
  if (!(s.isTournament ? ['A', 'B', 'C'] : ['A', 'B']).contains(team)) {
    return null;
  }
  final result = s.result;
  if (result == null) return null;
  if (!s.isTournament) {
    if (s.scoreA == null || s.scoreB == null) return null;
    final expected = s.scoreA == s.scoreB
        ? 'DRAW'
        : s.scoreA! > s.scoreB!
        ? 'A'
        : 'B';
    if (result != expected) return null;
  }

  if (['A', 'B', 'C'].contains(result)) return team == result ? 'W' : 'L';
  if (result == 'DRAW_ALL' || (!s.isTournament && result == 'DRAW')) return 'D';
  final drawn = switch (result) {
    'DRAW_AB' => ['A', 'B'],
    'DRAW_BC' => ['B', 'C'],
    'DRAW_AC' => ['A', 'C'],
    _ => <String>[],
  };
  return drawn.isEmpty || !s.isTournament
      ? null
      : drawn.contains(team)
      ? 'D'
      : 'L';
}

/// Stable ordering uses date and id; player identity is never the display name
/// when the repository supplies an id. Historical callers without ids retain
/// their former interface.
List<FunRecord> computeGroupRecords({
  required List<ClosedSessionRecordRow> sessions,
  required List<ParticipationRecordRow> participations,
  Set<String> invalidAssistSessions = const {},
}) {
  if (sessions.isEmpty) return const [];
  final ordered = [...sessions]
    ..sort((a, b) {
      final date = b.playedAt.compareTo(a.playedAt);
      return date != 0 ? date : b.sessionId.compareTo(a.sessionId);
    });
  final bySession = {for (final s in ordered) s.sessionId: s};
  final classic = ordered
      .where(
        (s) =>
            !s.isTournament &&
            s.scoreA != null &&
            s.scoreB != null &&
            s.scoreA! >= 0 &&
            s.scoreB! >= 0,
      )
      .toList();
  final records = <FunRecord>[];
  final scoreRecords = <FunRecord>[];
  if (classic.isNotEmpty) {
    final wildest = classic.reduce(
      (a, b) => b.scoreA! + b.scoreB! > a.scoreA! + a.scoreB! ? b : a,
    );
    final total = wildest.scoreA! + wildest.scoreB!;
    if (total > 0) {
      final tied = classic.where((s) => s.scoreA! + s.scoreB! == total).length;
      records.add(
        FunRecord(
          kind: FunRecordKind.wildestMatch,
          title: 'Match le plus fou',
          value: '$total buts',
          subtitle:
              'Score ${wildest.scoreA} – ${wildest.scoreB}${tied > 1 ? ' · dernier des $tied ex æquo' : ''}',
          sessionId: wildest.sessionId,
          playedAt: wildest.playedAt,
        ),
      );
    }
    final decisive = classic.where((s) => s.scoreA != s.scoreB).toList();
    if (decisive.isNotEmpty) {
      final biggest = decisive.reduce(
        (a, b) => (b.scoreA! - b.scoreB!).abs() > (a.scoreA! - a.scoreB!).abs()
            ? b
            : a,
      );
      final high = biggest.scoreA! > biggest.scoreB!
          ? biggest.scoreA!
          : biggest.scoreB!;
      final low = biggest.scoreA! < biggest.scoreB!
          ? biggest.scoreA!
          : biggest.scoreB!;
      final tied = decisive
          .where((s) => (s.scoreA! - s.scoreB!).abs() == high - low)
          .length;
      scoreRecords.add(
        FunRecord(
          kind: FunRecordKind.biggestWin,
          title: 'Plus grosse raclée',
          value: '$high – $low',
          subtitle:
              '+${high - low} buts d’écart${tied > 1 ? ' · dernier des $tied ex æquo' : ''}',
          sessionId: biggest.sessionId,
          playedAt: biggest.playedAt,
        ),
      );
    }
  }
  final unique = <String, Map<String, ParticipationRecordRow>>{};
  for (final p in participations) {
    if (!bySession.containsKey(p.sessionId)) continue;
    unique.putIfAbsent(p.identity, () => {}).putIfAbsent(p.sessionId, () => p);
  }
  final draws = <String, int>{};
  final streaks = <String, int>{};
  final names = <String, String>{};
  final bestAssists = <ParticipationRecordRow>[];
  var assistRecord = 1;
  for (final id in unique.keys.toList()..sort()) {
    final parts = unique[id]!.values.toList()
      ..sort((a, b) {
        final date = bySession[b.sessionId]!.playedAt.compareTo(
          bySession[a.sessionId]!.playedAt,
        );
        return date != 0 ? date : b.sessionId.compareTo(a.sessionId);
      });
    names[id] = parts.first.playerName;
    var ongoing = true;
    var streak = 0;
    for (final p in parts) {
      final session = bySession[p.sessionId]!;
      if (!invalidAssistSessions.contains(p.sessionId)) {
        if (p.assists > assistRecord) {
          assistRecord = p.assists;
          bestAssists.clear();
        }
        if (p.assists == assistRecord && p.assists >= 2) bestAssists.add(p);
      }
      if (!session.isRanked) continue;
      final outcome = _outcome(session, p.team);
      if (outcome == 'D' || (p.team.isEmpty && p.isDraw)) {
        draws[id] = (draws[id] ?? 0) + 1;
      }
      if (ongoing) {
        if (outcome == 'W' || outcome == 'D') {
          streak++;
        } else {
          ongoing = false;
        }
      }
    }
    if (streak >= 2) streaks[id] = streak;
  }
  void playerRecord(
    Map<String, int> counts,
    FunRecordKind kind,
    String title,
    String Function(int) description,
  ) {
    if (counts.isEmpty) return;
    final max = counts.values.reduce((a, b) => a > b ? a : b);
    final leaders = counts.keys.where((id) => counts[id] == max).toList()
      ..sort();
    records.add(
      FunRecord(
        kind: kind,
        title: title,
        value: leaders.length == 1
            ? names[leaders.single]!
            : '${leaders.length} joueurs ex æquo',
        subtitle:
            '${description(max)}${leaders.length > 1 ? ' · ex æquo : ${leaders.map((id) => names[id]).join(' · ')}' : ''}',
      ),
    );
  }

  playerRecord(
    streaks,
    FunRecordKind.unbeaten,
    'Muraille',
    (n) => '$n participations classées sans défaite',
  );
  final close = classic.where((s) => (s.scoreA! - s.scoreB!).abs() == 1).length;
  if (close > 0) {
    records.add(
      FunRecord(
        kind: FunRecordKind.closeGames,
        title: 'Suspense total',
        value: '$close séance${close > 1 ? 's' : ''}',
        subtitle: 'Classiques à un seul but d’écart',
      ),
    );
  }
  records.addAll(scoreRecords);
  playerRecord(
    draws,
    FunRecordKind.drawKing,
    'Roi du nul',
    (n) =>
        '$n match${n > 1 ? 's' : ''} nul${n > 1 ? 's' : ''} classé${n > 1 ? 's' : ''}',
  );
  if (bestAssists.isNotEmpty) {
    bestAssists.sort((a, b) {
      final date = bySession[b.sessionId]!.playedAt.compareTo(
        bySession[a.sessionId]!.playedAt,
      );
      return date != 0 ? date : a.identity.compareTo(b.identity);
    });
    final best = bestAssists.first;
    records.add(
      FunRecord(
        kind: FunRecordKind.topMatchAssists,
        title: 'Record passes (1 match)',
        value: '$assistRecord passes',
        subtitle: bestAssists.length == 1
            ? 'Réalisé par ${best.playerName}'
            : '${bestAssists.length} performances ex æquo · ${bestAssists.map((p) => p.playerName).join(' · ')}',
        sessionId: bestAssists.length == 1 ? best.sessionId : null,
        playedAt: bestAssists.length == 1
            ? bySession[best.sessionId]!.playedAt
            : null,
      ),
    );
  }
  return List.unmodifiable(records);
}
