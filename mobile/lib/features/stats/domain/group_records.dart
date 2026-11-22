enum FunRecordKind {
  wildestMatch,
  biggestWin,
  drawKing,
  topMatchAssists,
}

class FunRecord {
  const FunRecord({
    required this.kind,
    required this.title,
    required this.value,
    required this.subtitle,
  });

  final FunRecordKind kind;
  final String title;
  final String value;
  final String subtitle;
}

class ClosedSessionRecordRow {
  const ClosedSessionRecordRow({
    required this.sessionId,
    required this.playedAt,
    required this.isRanked,
    this.scoreA,
    this.scoreB,
    this.result,
  });

  final String sessionId;
  final DateTime playedAt;
  final int? scoreA;
  final int? scoreB;
  final String? result;
  final bool isRanked;
}

class ParticipationRecordRow {
  const ParticipationRecordRow({
    required this.playerName,
    required this.sessionId,
    required this.assists,
    required this.isDraw,
  });

  final String playerName;
  final String sessionId;
  final int assists;
  final bool isDraw;
}

List<FunRecord> computeGroupRecords({
  required List<ClosedSessionRecordRow> sessions,
  required List<ParticipationRecordRow> participations,
}) {
  if (sessions.isEmpty) return const [];

  final records = <FunRecord>[];
  final classicSessions = sessions
      .where((s) => s.scoreA != null && s.scoreB != null)
      .toList();

  if (classicSessions.isNotEmpty) {
    final wildest = classicSessions.reduce((a, b) {
      final totalA = a.scoreA! + a.scoreB!;
      final totalB = b.scoreA! + b.scoreB!;
      return totalB > totalA ? b : a;
    });
    final totalGoals = wildest.scoreA! + wildest.scoreB!;
    if (totalGoals > 0) {
      records.add(
        FunRecord(
          kind: FunRecordKind.wildestMatch,
          title: 'Match le plus fou',
          value: '$totalGoals buts',
          subtitle: 'Score ${wildest.scoreA} – ${wildest.scoreB}',
        ),
      );
    }

    final decisive = classicSessions
        .where((s) => (s.scoreA! - s.scoreB!).abs() > 0)
        .toList();
    if (decisive.isNotEmpty) {
      final biggest = decisive.reduce((a, b) {
        final diffA = (a.scoreA! - a.scoreB!).abs();
        final diffB = (b.scoreA! - b.scoreB!).abs();
        return diffB > diffA ? b : a;
      });
      final high =
          biggest.scoreA! > biggest.scoreB! ? biggest.scoreA! : biggest.scoreB!;
      final low =
          biggest.scoreA! > biggest.scoreB! ? biggest.scoreB! : biggest.scoreA!;
      records.add(
        FunRecord(
          kind: FunRecordKind.biggestWin,
          title: 'Plus grosse raclée',
          value: '$high – $low',
          subtitle: '+${high - low} buts d’écart',
        ),
      );
    }
  }

  final drawsByPlayer = <String, int>{};
  ParticipationRecordRow? bestAssists;
  for (final p in participations) {
    if (p.isDraw) {
      drawsByPlayer[p.playerName] = (drawsByPlayer[p.playerName] ?? 0) + 1;
    }
    if (p.assists >= 2 &&
        (bestAssists == null || p.assists > bestAssists.assists)) {
      bestAssists = p;
    }
  }

  if (drawsByPlayer.isNotEmpty) {
    final topDraw = drawsByPlayer.entries.reduce(
      (a, b) => b.value > a.value ? b : a,
    );
    records.add(
      FunRecord(
        kind: FunRecordKind.drawKing,
        title: 'Roi du nul',
        value: topDraw.key,
        subtitle: topDraw.value > 1
            ? '${topDraw.value} matchs nuls'
            : '1 match nul',
      ),
    );
  }

  if (bestAssists != null) {
    records.add(
      FunRecord(
        kind: FunRecordKind.topMatchAssists,
        title: 'Record passes (1 match)',
        value: '${bestAssists.assists} passes',
        subtitle: 'Réalisé par ${bestAssists.playerName}',
      ),
    );
  }

  return records;
}
