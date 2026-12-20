// Explicit fixture values document boundaries.
// ignore_for_file: avoid_redundant_argument_values
import 'package:flutter_test/flutter_test.dart';
import 'package:statoo/features/players/domain/player_badge_progress.dart';
import 'package:statoo/features/players/domain/player_badges.dart';
import 'package:statoo/features/players/domain/player_detail_data.dart';

PlayerMatchHistoryItem game(
  String id, {
  String player = 'p',
  String team = 'A',
  String? result = 'A',
  bool ranked = true,
  bool closed = true,
  bool tournament = false,
  int goals = 0,
  int assists = 0,
  int red = 0,
  int? a = 3,
  int? b = 1,
  int day = 1,
}) => PlayerMatchHistoryItem(
  participationId: 'pt-$id-$player',
  sessionId: id,
  playerId: player,
  team: team,
  goals: goals,
  assists: assists,
  yellowCards: 0,
  redCards: red,
  playedAt: DateTime(2026, 10, day),
  status: closed ? 'CLOSED' : 'DRAFT',
  isRanked: ranked,
  isTournament: tournament,
  scoreA: a,
  scoreB: b,
  result: result,
);
List<PlayerBadgeProgress> progress(List<PlayerMatchHistoryItem> h) =>
    computePlayerBadgeProgress(h, playerId: 'p');
PlayerBadgeProgress at(List<PlayerMatchHistoryItem> h, PlayerBadgeId id) =>
    progress(h).singleWhere((p) => p.badge.id == id);
void main() {
  for (final scores in <(int?, int?)>[(0, 3), (null, 3), (3, null), (-1, 0)]) {
    test(
      'corrupt classic result ${scores.$1}/${scores.$2} cannot unlock a streak',
      () {
        final h = [
          for (var i = 0; i < 3; i++)
            game('s$i', day: i + 1, a: scores.$1, b: scores.$2, result: 'A'),
        ];
        expect(h.first.isWin, isFalse);
        expect(h.first.outcomeText, 'Résultat indisponible');
        final streak = at(h, PlayerBadgeId.winStreak);
        expect(streak.current, 0);
        expect(streak.badge.unlocked, isFalse);
      },
    );
  }
  for (final result in ['A', 'B', 'DRAW']) {
    for (final team in ['A', 'B']) {
      test('valid classic $result/$team keeps its outcome', () {
        final m = game(
          'valid',
          team: team,
          result: result,
          a: result == 'B' ? 0 : 3,
          b: result == 'DRAW'
              ? 3
              : result == 'B'
              ? 3
              : 1,
        );
        expect(m.isDraw, result == 'DRAW');
        expect(m.isWin, result == team);
        expect(m.isLoss, result != 'DRAW' && result != team);
      });
    }
  }
  test('contradictory classic draw is unknown rather than a draw', () {
    expect(
      game('invalid', result: 'DRAW', a: 3, b: 1).outcomeText,
      'Résultat indisponible',
    );
  });

  test('empty proposes attendance 0/5 rather than demo wins', () {
    final next = nextPlayerBadge(progress([]));
    expect(next!.badge.id, PlayerBadgeId.ironMan);
    expect(next.current, 0);
    expect(next.target, 5);
    expect(next.fraction, 0);
  });
  test('current ranked streak 2/3 and permanent threshold unchanged', () {
    final h = [game('a'), game('b', day: 2)];
    final s = at(h, PlayerBadgeId.winStreak);
    expect(s.current, 2);
    expect(s.target, 3);
    expect(nextPlayerBadge(progress(h))!.badge.id, PlayerBadgeId.winStreak);
    expect(s.badge.unlocked, isFalse);
    h.add(game('c', day: 3));
    expect(at(h, PlayerBadgeId.winStreak).badge.unlocked, isTrue);
  });
  for (final result in ['B', 'DRAW', null]) {
    test('loss draw unknown reset current $result', () {
      final h = [
        game('a'),
        game('b', day: 2),
        game('c', day: 3, result: result),
      ];
      expect(at(h, PlayerBadgeId.winStreak).current, 0);
      expect(at(h, PlayerBadgeId.winStreak).badge.count, 2);
    });
  }
  test('permanent achievement not relocked after loss', () {
    final h = [
      game('a'),
      game('b', day: 2),
      game('c', day: 3),
      game('d', day: 4, result: 'B'),
    ];
    expect(at(h, PlayerBadgeId.winStreak).badge.unlocked, isTrue);
    expect(
      nextPlayerBadge(progress(h))!.badge.id,
      isNot(PlayerBadgeId.winStreak),
    );
  });
  test(
    'friendly ignored for streak and counts appearances; drafts excluded',
    () {
      final h = [
        game('a'),
        game('friendly', ranked: false, result: 'B', day: 2),
        game('draft', closed: false, day: 3),
        game('b', day: 4),
      ];
      expect(at(h, PlayerBadgeId.winStreak).current, 2);
      expect(at(h, PlayerBadgeId.ironMan).current, 3);
    },
  );
  for (final id in [PlayerBadgeId.hatTrick, PlayerBadgeId.playmaker]) {
    test('single-session progress not cumulative $id', () {
      final h = [
        game(
          'a',
          goals: id == PlayerBadgeId.hatTrick ? 2 : 0,
          assists: id == PlayerBadgeId.playmaker ? 2 : 0,
        ),
        game('b', day: 2, goals: 1, assists: 1),
      ];
      expect(at(h, id).current, 2);
      expect(at(h, id).target, 3);
      expect(at(h, id).explanation, contains('séance'));
    });
  }
  test('five closed appearances unlock attendance including friendlies', () {
    final h = [
      for (var i = 0; i < 7; i++) game('s$i', day: i + 1, ranked: false),
    ];
    expect(at(h, PlayerBadgeId.ironMan).badge.unlocked, isTrue);
    expect(at(h, PlayerBadgeId.ironMan).current, 5);
    expect(at(h, PlayerBadgeId.ironMan).fraction, 1);
  });
  test('foreign identity never contributes', () {
    final h = [
      for (var i = 0; i < 5; i++)
        game('s$i', player: 'foreign', goals: 3, day: i + 1),
    ];
    expect(at(h, PlayerBadgeId.ironMan).current, 0);
    expect(progress(h).any((p) => p.badge.unlocked), isFalse);
  });
  test('duplicate own session rejected', () {
    expect(() => progress([game('a'), game('a')]), throwsFormatException);
  });
  test('equal dates deterministic by session id and reversed input', () {
    final h = [game('a', result: 'B'), game('b'), game('c')];
    expect(at(h, PlayerBadgeId.winStreak).current, 2);
    expect(at(h.reversed.toList(), PlayerBadgeId.winStreak).current, 2);
  });
  test('disciplinary badge not suggested as a goal', () {
    expect(
      progress([game('a', red: 1)]).map((p) => p.badge.id),
      isNot(contains(PlayerBadgeId.friendlyButcher)),
    );
    expect(
      computePlayerBadges([game('a', red: 1)])
          .singleWhere((b) => b.id == PlayerBadgeId.friendlyButcher)
          .unlocked,
      isTrue,
    );
  });
  test('all positive goals achieved yields no next badge', () {
    final h = [
      for (var i = 0; i < 5; i++)
        game('s$i', day: i + 1, goals: 3, assists: 3, a: 9, b: 0),
    ];
    expect(nextPlayerBadge(progress(h)), isNull);
  });
  for (final result in [
    'A',
    'B',
    'C',
    'DRAW_AB',
    'DRAW_AC',
    'DRAW_BC',
    'DRAW_ALL',
  ]) {
    for (final team in ['A', 'B', 'C']) {
      test('tournament $result team $team', () {
        final g = game(
          't',
          team: team,
          result: result,
          tournament: true,
          a: null,
          b: null,
        );
        final drawn = switch (result) {
          'DRAW_AB' => ['A', 'B'],
          'DRAW_AC' => ['A', 'C'],
          'DRAW_BC' => ['B', 'C'],
          'DRAW_ALL' => ['A', 'B', 'C'],
          _ => <String>[],
        };
        expect(g.isWin, result == team);
        expect(g.isDraw, drawn.contains(team));
        expect(g.isLoss, result != team && !drawn.contains(team));
        expect(
          g.outcomeText,
          result == team
              ? 'Victoire'
              : drawn.contains(team)
              ? 'Nul'
              : 'Défaite',
        );
      });
    }
  }
  test('unknown outcome neutral not defeat', () {
    expect(game('a', result: null).outcomeText, 'Résultat indisponible');
  });
  test('tournament stale scores never unlock clean sheet', () {
    final h = [game('t', team: 'A', result: 'A', tournament: true, a: 9, b: 0)];
    expect(at(h, PlayerBadgeId.cleanSheet).badge.unlocked, isFalse);
  });
  test('partial draw third team breaks streak, winner C progresses', () {
    final h = [
      game('a', team: 'C', result: 'C', tournament: true),
      game('b', team: 'C', result: 'C', tournament: true, day: 2),
    ];
    expect(at(h, PlayerBadgeId.winStreak).current, 2);
    h.add(game('c', team: 'C', result: 'DRAW_AB', tournament: true, day: 3));
    expect(at(h, PlayerBadgeId.winStreak).current, 0);
  });
}
