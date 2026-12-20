import 'player_detail_data.dart';

enum PlayerBadgeId {
  hatTrick,
  playmaker,
  winStreak,
  cleanSheet,
  ironMan,
  friendlyButcher,
}

class PlayerBadge {
  const PlayerBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.count,
    required this.unlocked,
  });

  final PlayerBadgeId id;
  final String title;
  final String description;
  final int count;
  final bool unlocked;
}

abstract final class PlayerBadgeRules {
  static const goals = 3;
  static const assists = 3;
  static const wins = 3;
  static const appearances = 5;
}

List<PlayerMatchHistoryItem> closedBadgeHistory(
  List<PlayerMatchHistoryItem> history,
) {
  final closed = history.where((m) => m.isClosed).toList()
    ..sort((a, b) {
      final date = a.playedAt.compareTo(b.playedAt);
      return date != 0 ? date : a.sessionId.compareTo(b.sessionId);
    });
  final seen = <String, Set<String>>{};
  for (final m in closed) {
    if (!seen.putIfAbsent(m.playerId, () => {}).add(m.sessionId)) {
      throw const FormatException('Participation en double dans l’historique.');
    }
  }
  return closed;
}

/// Computes all unlockable player badges directly from closed match history
/// (`participations` remains the single source of truth).
List<PlayerBadge> computePlayerBadges(List<PlayerMatchHistoryItem> history) {
  final closed = closedBadgeHistory(history);

  var hatTricks = 0;
  var playmakers = 0;
  var cleanSheets = 0;
  var redCardsTotal = 0;
  var currentWinStreak = 0;
  var maxWinStreak = 0;

  for (final match in closed) {
    if (match.goals >= PlayerBadgeRules.goals) hatTricks++;
    if (match.assists >= PlayerBadgeRules.assists) playmakers++;
    redCardsTotal += match.redCards;

    if (match.isWin && !match.isTournament) {
      final isCleanSheet =
          (match.team == 'A' && match.scoreB == 0 && (match.scoreA ?? 0) > 0) ||
          (match.team == 'B' && match.scoreA == 0 && (match.scoreB ?? 0) > 0);
      if (isCleanSheet) cleanSheets++;
    }

    if (match.isRanked) {
      if (match.isWin) {
        currentWinStreak++;
        if (currentWinStreak > maxWinStreak) {
          maxWinStreak = currentWinStreak;
        }
      } else {
        currentWinStreak = 0;
      }
    }
  }

  final appearances = closed.length;

  return [
    PlayerBadge(
      id: PlayerBadgeId.hatTrick,
      title: 'Hat-trick',
      description: '3+ buts en un match',
      count: hatTricks,
      unlocked: hatTricks > 0,
    ),
    PlayerBadge(
      id: PlayerBadgeId.playmaker,
      title: "Chef d'orchestre",
      description: '3+ passes en un match',
      count: playmakers,
      unlocked: playmakers > 0,
    ),
    PlayerBadge(
      id: PlayerBadgeId.winStreak,
      title: 'Série de feu',
      description: '3 victoires de suite',
      count: maxWinStreak,
      unlocked: maxWinStreak >= PlayerBadgeRules.wins,
    ),
    PlayerBadge(
      id: PlayerBadgeId.cleanSheet,
      title: 'Muraille',
      description: 'Victoire sans encaisser',
      count: cleanSheets,
      unlocked: cleanSheets > 0,
    ),
    PlayerBadge(
      id: PlayerBadgeId.ironMan,
      title: 'Fidèle au poste',
      description: '5+ séances jouées',
      count: appearances,
      unlocked: appearances >= PlayerBadgeRules.appearances,
    ),
    PlayerBadge(
      id: PlayerBadgeId.friendlyButcher,
      title: 'Boucher amical',
      description: 'Carton rouge reçu',
      count: redCardsTotal,
      unlocked: redCardsTotal > 0,
    ),
  ];
}
