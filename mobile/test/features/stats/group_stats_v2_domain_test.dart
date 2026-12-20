// Explicit fixture values document the expected boundary scenarios.
// ignore_for_file: avoid_redundant_argument_values

import 'package:flutter_test/flutter_test.dart';
import 'package:statoo/features/stats/domain/group_records.dart';
import 'package:statoo/features/stats/domain/group_stats.dart';

final day = DateTime(2026, 10, 15);
StatsSession s(
  String id, {
  int? a = 2,
  int? b = 1,
  bool ranked = true,
  bool tournament = false,
  bool closed = true,
  int ua = 0,
  int ub = 0,
  int uc = 0,
  String? result = 'A',
  int offset = 0,
}) => StatsSession(
  id: id,
  playedAt: day.add(Duration(days: offset)),
  isRanked: ranked,
  isTournament: tournament,
  isClosed: closed,
  scoreA: a,
  scoreB: b,
  unassignedA: ua,
  unassignedB: ub,
  unassignedC: uc,
  result: result,
);
StatsParticipation p(
  String id,
  String session, {
  String? name,
  String team = 'A',
  int goals = 0,
  int assists = 0,
  int yellow = 0,
  int red = 0,
}) => StatsParticipation(
  playerId: id,
  playerName: name ?? id,
  sessionId: session,
  team: team,
  goals: goals,
  assists: assists,
  yellowCards: yellow,
  redCards: red,
);
GroupStats calc(
  List<StatsSession> sessions,
  List<StatsParticipation> parts, {
  int invalid = 0,
}) => GroupStats.calculate(
  sessions: sessions,
  participations: parts,
  activePlayers: 7,
  totalPlayers: 9,
  invalidParticipations: invalid,
);
void main() {
  test('empty is neutral, no computed ratios or false integrity', () {
    final g = calc([], []);
    expect(g.totals.totalSessions, 0);
    expect(g.mobilizedPlayers, 0);
    expect(g.averageAttendance, isNull);
    expect(g.assistedPercent, isNull);
    expect(g.integrityVerified, isFalse);
    expect(g.records, isEmpty);
  });
  test('closed only, mobilized distinct and archived still count', () {
    final g = calc(
      [s('a'), s('b', ranked: false), s('draft', closed: false)],
      [
        p('p', 'a', goals: 1, assists: 1),
        p('r', 'a', goals: 1),
        p('q', 'a', team: 'B', goals: 1),
        p('p', 'b', goals: 2),
        p('q', 'b', team: 'B', goals: 1),
        p('new', 'draft', goals: 99),
      ],
    );
    expect(g.totals.totalSessions, 2);
    expect(g.totals.rankedSessions, 1);
    expect(g.totals.friendlySessions, 1);
    expect(g.totals.totalGoals, 6);
    expect(g.mobilizedPlayers, 3);
    expect(g.averageAttendance, 2.5);
    expect(g.totals.activePlayers, 7);
    expect(g.assistedPercent, closeTo(100 / 6, 0.001));
    expect(g.integrityVerified, isTrue);
  });
  test('per-session and per-team mismatches cannot cancel', () {
    final g = calc(
      [s('a'), s('b')],
      [
        p('p', 'a', goals: 3),
        p('q', 'a', team: 'B'),
        p('p', 'b', goals: 1),
        p('q', 'b', team: 'B', goals: 2),
      ],
    );
    expect(g.totals.totalGoals, g.totals.totalPlayerGoals);
    expect(g.sessionsToCheck, 2);
    expect(g.integrityVerified, isFalse);
  });
  test('explicit unassigned is not fully attributed', () {
    final g = calc(
      [s('a', ua: 1)],
      [p('p', 'a', goals: 1), p('q', 'a', team: 'B', goals: 1)],
    );
    expect(g.unassignedGoals, 1);
    expect(g.sessionsToCheck, 1);
    expect(g.integrityVerified, isFalse);
  });
  test(
    'tournament ignores stale classic score, three teams and unassigned',
    () {
      final g = calc(
        [s('t', tournament: true, a: 99, b: 99, uc: 1)],
        [
          p('p', 't', goals: 3),
          p('q', 't', team: 'B', goals: 2),
          p('r', 't', team: 'C', goals: 1),
        ],
      );
      expect(g.totals.totalGoals, 7);
      expect(g.classicSessions, 0);
      expect(g.tournamentSessions, 1);
      expect(g.integrityVerified, isFalse);
      expect(g.sessionsToCheck, 1);
      expect(
        g.records.where((r) => r.kind == FunRecordKind.wildestMatch),
        isEmpty,
      );
    },
  );
  test('tournament-only cannot claim independent score verification', () {
    final g = calc([s('t', tournament: true)], [p('p', 't', goals: 3)]);
    expect(g.sessionsToCheck, 0);
    expect(g.integrityVerified, isFalse);
  });
  test('missing classic score unknown, not zero or success', () {
    final g = calc([s('a', a: null)], [p('p', 'a', goals: 1)]);
    expect(g.goalsKnown, isFalse);
    expect(g.sessionsToCheck, 1);
    expect(g.assistedPercent, isNull);
    expect(g.integrityVerified, isFalse);
  });
  test('zero-zero is valid, ratio undefined', () {
    final g = calc([s('a', a: 0, b: 0, result: 'DRAW')], []);
    expect(g.integrityVerified, isTrue);
    expect(g.assistedPercent, isNull);
    expect(g.averageAttendance, 0);
  });
  test('excess assists are not clamped or shown as reliable ratio', () {
    final g = calc(
      [s('a')],
      [p('p', 'a', goals: 2, assists: 4), p('q', 'a', team: 'B', goals: 1)],
    );
    expect(g.assistedPercent, isNull);
    expect(g.sessionsToCheck, 1);
    expect(g.integrityVerified, isFalse);
  });
  test('assists cannot compensate between teams', () {
    final g = calc(
      [s('a', a: 2, b: 2)],
      [p('p', 'a', goals: 2, assists: 3), p('q', 'a', team: 'B', goals: 2)],
    );
    expect(g.sessionsToCheck, 1);
    expect(g.assistedPercent, isNull);
    expect(g.integrityVerified, isFalse);
  });
  for (final tournament in [false, true]) {
    final team = tournament ? 'C' : 'A';
    test('self-assist $tournament cannot verify ratio or record', () {
      final g = calc(
        [s('bad', a: 2, b: 0, tournament: tournament)],
        [p('p', 'bad', team: team, goals: 2, assists: 2)],
      );
      expect(g.sessionsToCheck, 1);
      expect(g.assistedPercent, isNull);
      expect(g.integrityVerified, isFalse);
      expect(
        g.records.where((r) => r.kind == FunRecordKind.topMatchAssists),
        isEmpty,
      );
    });
    test('unassigned goals cannot justify assists $tournament', () {
      final g = calc(
        [
          s(
            'bad',
            a: 2,
            b: 0,
            tournament: tournament,
            ua: tournament ? 0 : 2,
            uc: tournament ? 2 : 0,
          ),
        ],
        [p('p', 'bad', team: team, assists: 2)],
      );
      expect(g.sessionsToCheck, 1);
      expect(g.assistedPercent, isNull);
      expect(
        g.records.where((r) => r.kind == FunRecordKind.topMatchAssists),
        isEmpty,
      );
    });
    test('valid teammate assists $tournament remain counted', () {
      final g = calc(
        [s('valid', a: 2, b: 0, tournament: tournament)],
        [
          p('p', 'valid', team: team, assists: 2),
          p('scorer', 'valid', team: team, goals: 2),
        ],
      );
      expect(g.sessionsToCheck, 0);
      expect(g.assistedPercent, 100);
      expect(
        g.records
            .singleWhere((r) => r.kind == FunRecordKind.topMatchAssists)
            .value,
        '2 passes',
      );
    });
  }
  test('foreign or orphan participation invalidates success', () {
    final g = calc([s('a', a: 0, b: 0)], [], invalid: 1);
    expect(g.invalidParticipations, 1);
    expect(g.integrityVerified, isFalse);
  });
  for (final negative in ['goals', 'assists', 'yellow', 'red']) {
    test('negative $negative rejected', () {
      expect(
        () => calc(
          [s('a')],
          [
            p(
              'p',
              'a',
              goals: negative == 'goals' ? -1 : 0,
              assists: negative == 'assists' ? -1 : 0,
              yellow: negative == 'yellow' ? -1 : 0,
              red: negative == 'red' ? -1 : 0,
            ),
          ],
        ),
        throwsFormatException,
      );
    });
  }
  test('negative score rejected', () {
    expect(() => calc([s('a', a: -1)], []), throwsFormatException);
  });
  test('duplicate player/session rejected instead of double count', () {
    expect(
      () => calc([s('a')], [p('p', 'a'), p('p', 'a')]),
      throwsFormatException,
    );
  });
  test('homonyms do not merge draw records', () {
    final g = calc(
      [s('a', a: 1, b: 1, result: 'DRAW'), s('b', a: 1, b: 1, result: 'DRAW')],
      [
        p('id1', 'a', name: 'Alex'),
        p('id2', 'a', name: 'Alex'),
        p('id1', 'b', name: 'Alex'),
      ],
    );
    final r = g.records.singleWhere((r) => r.kind == FunRecordKind.drawKing);
    expect(r.value, 'Alex');
    expect(r.subtitle, contains('2'));
  });
  test('draw ties explicitly name distinct winners', () {
    final g = calc(
      [s('a', a: 1, b: 1, result: 'DRAW')],
      [p('id1', 'a', name: 'Alex'), p('id2', 'a', name: 'Alex')],
    );
    final r = g.records.singleWhere((r) => r.kind == FunRecordKind.drawKing);
    expect(r.value, contains('2 joueurs'));
    expect(r.subtitle, contains('ex æquo'));
  });
  test('unbeaten current streak stops at latest loss, not historic best', () {
    final g = calc(
      [
        s('a', offset: -3),
        s('b', offset: -2),
        s('c', offset: -1),
        s('d', result: 'B'),
      ],
      [
        for (final id in ['a', 'b', 'c', 'd']) p('p', id),
      ],
    );
    expect(g.records.where((r) => r.kind == FunRecordKind.unbeaten), isEmpty);
  });
  test('unbeaten ignores absence and friendly, draws count, threshold two', () {
    final g = calc(
      [
        s('a', offset: -4),
        s('friendly', offset: -3, ranked: false, result: 'B'),
        s('absent', offset: -2, result: 'B'),
        s('b', a: 1, b: 1, offset: -1, result: 'DRAW'),
        s('c'),
      ],
      [p('p', 'a'), p('p', 'friendly'), p('p', 'b'), p('p', 'c'), p('q', 'c')],
    );
    final r = g.records.singleWhere((r) => r.kind == FunRecordKind.unbeaten);
    expect(r.value, 'p');
    expect(r.subtitle, contains('3'));
    expect(r.subtitle, contains('classées'));
  });
  for (final result in ['DRAW_AB', 'DRAW_AC', 'DRAW_BC', 'DRAW_ALL']) {
    test('partial tournament result $result respects third team loss', () {
      final g = calc(
        [
          s('a', offset: -1, tournament: true, result: 'DRAW_ALL'),
          s('t', tournament: true, result: result),
        ],
        [p('p', 'a', team: 'C'), p('p', 't', team: 'C')],
      );
      final streaks = g.records.where((r) => r.kind == FunRecordKind.unbeaten);
      if (result == 'DRAW_AB') {
        expect(streaks, isEmpty);
      } else {
        expect(streaks.single.subtitle, contains('2'));
      }
    });
  }
  test('known win then tournament draw yields current unbeaten', () {
    final g = calc(
      [s('a', offset: -1), s('t', tournament: true, result: 'DRAW_AB')],
      [p('p', 'a'), p('p', 't')],
    );
    expect(
      g.records.singleWhere((r) => r.kind == FunRecordKind.unbeaten).subtitle,
      contains('2'),
    );
  });
  test('contradictory classic result cannot invent an unbeaten streak', () {
    final g = calc(
      [s('a', offset: -1), s('b', a: 0, b: 1, result: 'A')],
      [p('p', 'a'), p('p', 'b')],
    );
    expect(g.records.where((r) => r.kind == FunRecordKind.unbeaten), isEmpty);
  });
  test('invalid assist record excluded, valid other session retained', () {
    final g = calc(
      [s('a', a: 2, b: 2), s('b')],
      [
        p('p', 'a', goals: 2, assists: 3),
        p('q', 'a', team: 'B', goals: 2),
        p('p', 'b', assists: 2),
        p('r', 'b', goals: 2),
        p('q', 'b', team: 'B', goals: 1),
      ],
    );
    final record = g.records.singleWhere(
      (r) => r.kind == FunRecordKind.topMatchAssists,
    );
    expect(record.value, '2 passes');
    expect(record.sessionId, 'b');
  });
  test('unknown latest result breaks unbeaten', () {
    final g = calc(
      [s('a', offset: -2), s('b', offset: -1), s('c', result: null)],
      [p('p', 'a'), p('p', 'b'), p('p', 'c')],
    );
    expect(g.records.where((r) => r.kind == FunRecordKind.unbeaten), isEmpty);
  });
  test(
    'suspense excludes tournaments, counts classic one-goal margins only',
    () {
      final g = calc([
        s('a'),
        s('b', ranked: false, a: 0),
        s('c', b: 2),
        s('t', tournament: true),
      ], []);
      expect(
        g.records.singleWhere((r) => r.kind == FunRecordKind.closeGames).value,
        '2 séances',
      );
    },
  );
  test('record ties deterministic on date and id, latest explicit', () {
    final sessions = [s('a', offset: -1), s('b')];
    final a = calc(sessions, []).records.first;
    final b = calc(sessions.reversed.toList(), []).records.first;
    expect(a.sessionId, 'b');
    expect(a.sessionId, b.sessionId);
    expect(a.playedAt, day);
    expect(a.subtitle, contains('ex æquo'));
  });
  test(
    'records ignore unrelated participant session and remain immutable input',
    () {
      final sessions = [s('a')];
      final parts = [p('p', 'foreign', goals: 99, assists: 99)];
      final g = calc(sessions, parts);
      expect(g.mobilizedPlayers, 0);
      expect(g.totals.totalAssists, 0);
      expect(parts.length, 1);
      expect(sessions.length, 1);
    },
  );
}
