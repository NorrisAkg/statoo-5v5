class CoParticipationRow {
  const CoParticipationRow({
    required this.otherPlayerId,
    required this.otherName,
    required this.sameTeam,
    required this.isWin,
    required this.isLoss,
    required this.isDraw,
    this.otherNickname,
    this.otherAvatarUrl,
  });

  final String otherPlayerId;
  final String otherName;
  final String? otherNickname;
  final String? otherAvatarUrl;
  final bool sameTeam;
  final bool isWin;
  final bool isLoss;
  final bool isDraw;

  String get displayName =>
      (otherNickname != null && otherNickname!.trim().isNotEmpty)
          ? otherNickname!.trim()
          : otherName;
}

class ChemistryPartner {
  const ChemistryPartner({
    required this.playerId,
    required this.displayName,
    required this.matches,
    required this.wins,
    required this.losses,
    required this.draws,
    this.avatarUrl,
  });

  final String playerId;
  final String displayName;
  final String? avatarUrl;
  final int matches;
  final int wins;
  final int losses;
  final int draws;

  double get winRate => matches > 0 ? wins / matches : 0.0;
  double get lossRate => matches > 0 ? losses / matches : 0.0;
}

class PlayerChemistry {
  const PlayerChemistry({this.bestAlly, this.nemesis});

  static const int minSharedMatches = 3;
  static const PlayerChemistry empty = PlayerChemistry();

  final ChemistryPartner? bestAlly;
  final ChemistryPartner? nemesis;

  bool get isEmpty => bestAlly == null && nemesis == null;
}

class _Accumulator {
  _Accumulator({
    required this.playerId,
    required this.displayName,
    this.avatarUrl,
  });

  final String playerId;
  final String displayName;
  final String? avatarUrl;
  int matches = 0;
  int wins = 0;
  int losses = 0;
  int draws = 0;

  ChemistryPartner toPartner() => ChemistryPartner(
    playerId: playerId,
    displayName: displayName,
    avatarUrl: avatarUrl,
    matches: matches,
    wins: wins,
    losses: losses,
    draws: draws,
  );
}

PlayerChemistry computePlayerChemistry(
  List<CoParticipationRow> rows, {
  int minMatches = PlayerChemistry.minSharedMatches,
}) {
  if (rows.isEmpty) return PlayerChemistry.empty;

  final allies = <String, _Accumulator>{};
  final opponents = <String, _Accumulator>{};

  for (final row in rows) {
    final target = row.sameTeam ? allies : opponents;
    final acc = target.putIfAbsent(
      row.otherPlayerId,
      () => _Accumulator(
        playerId: row.otherPlayerId,
        displayName: row.displayName,
        avatarUrl: row.otherAvatarUrl,
      ),
    );
    acc.matches++;
    if (row.isWin) acc.wins++;
    if (row.isLoss) acc.losses++;
    if (row.isDraw) acc.draws++;
  }

  final qualifiedAllies = allies.values
      .where((a) => a.matches >= minMatches && a.wins > 0)
      .map((a) => a.toPartner())
      .toList()
    ..sort((a, b) {
      final rateCmp = b.winRate.compareTo(a.winRate);
      if (rateCmp != 0) return rateCmp;
      final matchCmp = b.matches.compareTo(a.matches);
      if (matchCmp != 0) return matchCmp;
      final winCmp = b.wins.compareTo(a.wins);
      if (winCmp != 0) return winCmp;
      return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
    });

  final qualifiedOpponents = opponents.values
      .where((a) => a.matches >= minMatches && a.losses > 0)
      .map((a) => a.toPartner())
      .toList()
    ..sort((a, b) {
      final rateCmp = b.lossRate.compareTo(a.lossRate);
      if (rateCmp != 0) return rateCmp;
      final matchCmp = b.matches.compareTo(a.matches);
      if (matchCmp != 0) return matchCmp;
      final lossCmp = b.losses.compareTo(a.losses);
      if (lossCmp != 0) return lossCmp;
      return a.displayName.toLowerCase().compareTo(b.displayName.toLowerCase());
    });

  return PlayerChemistry(
    bestAlly: qualifiedAllies.isEmpty ? null : qualifiedAllies.first,
    nemesis: qualifiedOpponents.isEmpty ? null : qualifiedOpponents.first,
  );
}
