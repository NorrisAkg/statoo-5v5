import 'player_badges.dart';
import 'player_detail_data.dart';

class PlayerBadgeProgress {
  const PlayerBadgeProgress({
    required this.badge,
    required this.current,
    required this.target,
    required this.explanation,
  });
  final PlayerBadge badge;
  final int current;
  final int target;
  final String explanation;
  double get fraction => (current / target).clamp(0.0, 1.0);
}

List<PlayerBadgeProgress> computePlayerBadgeProgress(
  List<PlayerMatchHistoryItem> history, {
  required String playerId,
}) {
  final closed = closedBadgeHistory(
    history.where((m) => m.playerId == playerId).toList(),
  );
  final badges = {for (final b in computePlayerBadges(closed)) b.id: b};
  var streak = 0;
  var bestGoals = 0;
  var bestAssists = 0;
  for (final m in closed) {
    if (m.isRanked) streak = m.isWin ? streak + 1 : 0;
    if (m.goals > bestGoals) bestGoals = m.goals;
    if (m.assists > bestAssists) bestAssists = m.assists;
  }
  PlayerBadgeProgress item(
    PlayerBadgeId id,
    int value,
    int target,
    String explanation,
  ) => PlayerBadgeProgress(
    badge: badges[id]!,
    current: value.clamp(0, target),
    target: target,
    explanation: explanation,
  );
  return List.unmodifiable([
    item(
      PlayerBadgeId.winStreak,
      streak,
      PlayerBadgeRules.wins,
      'Victoires classées consécutives · série actuelle',
    ),
    item(
      PlayerBadgeId.ironMan,
      closed.length,
      PlayerBadgeRules.appearances,
      'Apparitions en séances clôturées, amicales incluses',
    ),
    item(
      PlayerBadgeId.hatTrick,
      bestGoals,
      PlayerBadgeRules.goals,
      'Buts en une séance · meilleure séance',
    ),
    item(
      PlayerBadgeId.playmaker,
      bestAssists,
      PlayerBadgeRules.assists,
      'Passes en une séance · meilleure séance',
    ),
    item(
      PlayerBadgeId.cleanSheet,
      badges[PlayerBadgeId.cleanSheet]!.unlocked ? 1 : 0,
      1,
      'Une victoire classique sans encaisser',
    ),
  ]);
}

PlayerBadgeProgress? nextPlayerBadge(List<PlayerBadgeProgress> progress) {
  final locked = progress.where((p) => !p.badge.unlocked).toList();
  if (locked.isEmpty) return null;
  var best = locked.first;
  for (final p in locked.skip(1)) {
    if (p.fraction > best.fraction) best = p;
  }
  if (best.current == 0) {
    return locked
            .where((p) => p.badge.id == PlayerBadgeId.ironMan)
            .firstOrNull ??
        best;
  }
  return best;
}
