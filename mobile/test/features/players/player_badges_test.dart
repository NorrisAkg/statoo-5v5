import 'package:flutter_test/flutter_test.dart';

import 'package:statoo/features/players/domain/player_badges.dart';
import 'package:statoo/features/players/domain/player_detail_data.dart';

PlayerMatchHistoryItem _match({
  required String sessionId,
  required DateTime playedAt,
  String team = 'A',
  int goals = 0,
  int assists = 0,
  int yellowCards = 0,
  int redCards = 0,
  String status = 'CLOSED',
  bool isRanked = true,
  int? scoreA = 3,
  int? scoreB = 1,
  String? result = 'A',
}) {
  return PlayerMatchHistoryItem(
    participationId: 'pt-$sessionId',
    sessionId: sessionId,
    playerId: 'p1',
    team: team,
    goals: goals,
    assists: assists,
    yellowCards: yellowCards,
    redCards: redCards,
    playedAt: playedAt,
    status: status,
    isRanked: isRanked,
    scoreA: scoreA,
    scoreB: scoreB,
    result: result,
  );
}

void main() {
  group('computePlayerBadges', () {
    test('retourne tous les badges verrouillés si historique vide', () {
      final badges = computePlayerBadges(const []);
      expect(badges, hasLength(6));
      expect(badges.where((b) => b.unlocked), isEmpty);
    });

    test('débloque Hat-trick (3+ buts), Chef d’orchestre (3+ passes) et Boucher amical (carton rouge)', () {
      final history = [
        _match(sessionId: 's1', playedAt: DateTime.utc(2026, 10, 1), goals: 2, assists: 2), // sous les seuils
        _match(sessionId: 's2', playedAt: DateTime.utc(2026, 10, 8), goals: 3, assists: 3, redCards: 1),
        _match(sessionId: 's3', playedAt: DateTime.utc(2026, 10, 15), goals: 4, assists: 0),
      ];

      final byId = {for (final b in computePlayerBadges(history)) b.id: b};
      expect(byId[PlayerBadgeId.hatTrick]!.unlocked, isTrue);
      expect(byId[PlayerBadgeId.hatTrick]!.count, 2);
      expect(byId[PlayerBadgeId.playmaker]!.unlocked, isTrue);
      expect(byId[PlayerBadgeId.playmaker]!.count, 1);
      expect(byId[PlayerBadgeId.friendlyButcher]!.unlocked, isTrue);
      expect(byId[PlayerBadgeId.friendlyButcher]!.count, 1);
    });

    test('débloque Série de feu sur 3 victoires classées consécutives et ignore les brouillons/amicaux', () {
      final history = [
        _match(sessionId: 's1', playedAt: DateTime.utc(2026, 10, 1), result: 'A'),
        _match(sessionId: 's2', playedAt: DateTime.utc(2026, 10, 8), result: 'B'), // casse la série
        _match(sessionId: 's3', playedAt: DateTime.utc(2026, 10, 15), result: 'A'),
        _match(sessionId: 's4', playedAt: DateTime.utc(2026, 10, 22), result: 'A'),
        _match(sessionId: 's5', playedAt: DateTime.utc(2026, 10, 29), result: 'A'),
        _match(sessionId: 's6', playedAt: DateTime.utc(2026, 11, 5), status: 'DRAFT', result: 'A'),
      ];

      final streak = computePlayerBadges(history)
          .firstWhere((b) => b.id == PlayerBadgeId.winStreak);
      expect(streak.unlocked, isTrue);
      expect(streak.count, 3);
    });

    test('débloque Muraille (clean sheet en victoire) et Fidèle au poste (5 séances clôturées)', () {
      final history = [
        _match(sessionId: 's1', playedAt: DateTime.utc(2026, 10, 1), team: 'A', scoreA: 4, scoreB: 0, result: 'A'),
        _match(sessionId: 's2', playedAt: DateTime.utc(2026, 10, 8), team: 'B', scoreA: 0, scoreB: 2, result: 'B'),
        _match(sessionId: 's3', playedAt: DateTime.utc(2026, 10, 15), team: 'A', scoreA: 0, scoreB: 0, result: 'DRAW'),
        _match(sessionId: 's4', playedAt: DateTime.utc(2026, 10, 22), team: 'A', scoreA: 2, scoreB: 1, result: 'A'),
        _match(sessionId: 's5', playedAt: DateTime.utc(2026, 10, 29), team: 'A', scoreA: 3, scoreB: 2, result: 'A'),
      ];

      final byId = {for (final b in computePlayerBadges(history)) b.id: b};
      expect(byId[PlayerBadgeId.cleanSheet]!.unlocked, isTrue);
      expect(byId[PlayerBadgeId.cleanSheet]!.count, 2); // s1 et s2, pas s3 (nul)
      expect(byId[PlayerBadgeId.ironMan]!.unlocked, isTrue);
      expect(byId[PlayerBadgeId.ironMan]!.count, 5);
    });
  });
}
