import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:statoo/features/schedule/domain/reminder_messages.dart';
import 'package:statoo/features/schedule/domain/rsvp_entry.dart';
import 'package:statoo/features/schedule/domain/schedule_calculator.dart';
import 'package:statoo/features/schedule/domain/schedule_exception.dart';
import 'package:statoo/features/schedule/domain/schedule_rule.dart';
import 'package:statoo/features/schedule/domain/upcoming_occurrence.dart';

void main() {
  final updatedAt = DateTime(2026, 12, 1, 9);

  ScheduleRule saturdayRule({
    String teamId = 't1',
    int weekday = DateTime.saturday,
    int hour = 10,
    int minute = 0,
    int durationMinutes = 60,
    String? location = 'Urban Soccer',
    bool enabled = true,
  }) {
    return ScheduleRule(
      teamId: teamId,
      weekday: weekday,
      hour: hour,
      minute: minute,
      durationMinutes: durationMinutes,
      location: location,
      enabled: enabled,
      updatedAt: updatedAt,
    );
  }

  group('formatOccurrenceDate & parseOccurrenceDate', () {
    test('formate et parse correctement YYYY-MM-DD avec zéros initiaux', () {
      expect(formatOccurrenceDate(DateTime(2026, 2, 5, 22, 30)), '2026-02-05');
      expect(parseOccurrenceDate('2026-02-05'), DateTime(2026, 2, 5));
    });
  });

  group('computeUpcomingOccurrence', () {
    test('retourne null si règle absente ou désactivée', () {
      expect(
        computeUpcomingOccurrence(
          rule: null,
          exceptions: const [],
          rsvps: const [],
          activePlayerIds: const ['p1'],
          now: DateTime(2026, 12, 9, 12),
        ),
        isNull,
      );
      expect(
        computeUpcomingOccurrence(
          rule: saturdayRule(enabled: false),
          exceptions: const [],
          rsvps: const [],
          activePlayerIds: const ['p1'],
          now: DateTime(2026, 12, 9, 12),
        ),
        isNull,
      );
    });

    test('nominal : depuis un mercredi, retourne le samedi suivant à 10h00', () {
      // Mercredi 9 déc 2026 -> Samedi 12 déc 2026 à 10h00
      final occ = computeUpcomingOccurrence(
        rule: saturdayRule(),
        exceptions: const [],
        rsvps: const [],
        activePlayerIds: const ['p1', 'p2', 'p3'],
        now: DateTime(2026, 12, 9, 14, 30),
      );
      expect(occ, isNotNull);
      expect(occ!.occurrenceDate, '2026-12-12');
      expect(occ.scheduledDateTime, DateTime(2026, 12, 12, 10));
      expect(occ.effectiveDateTime, DateTime(2026, 12, 12, 10));
      expect(occ.isMoved, isFalse);
      expect(occ.isCancelled, isFalse);
      expect(occ.location, 'Urban Soccer');
      expect(occ.counts, const RsvpCounts(noResponse: 3));
    });

    test('jour même : avant 10h et pendant la durée (10h30) reste ce samedi ; après 11h01 passe au samedi suivant', () {
      final rule = saturdayRule();

      final before = computeUpcomingOccurrence(
        rule: rule,
        exceptions: const [],
        rsvps: const [],
        activePlayerIds: const [],
        now: DateTime(2026, 12, 12, 9, 59),
      );
      expect(before!.occurrenceDate, '2026-12-12');

      final during = computeUpcomingOccurrence(
        rule: rule,
        exceptions: const [],
        rsvps: const [],
        activePlayerIds: const [],
        now: DateTime(2026, 12, 12, 10, 30),
      );
      expect(during!.occurrenceDate, '2026-12-12');

      final after = computeUpcomingOccurrence(
        rule: rule,
        exceptions: const [],
        rsvps: const [],
        activePlayerIds: const [],
        now: DateTime(2026, 12, 12, 11, 1),
      );
      expect(after!.occurrenceDate, '2026-12-19');
    });

    test('exception MOVED : conserve occurrenceDate et utilise movedTo comme date effective + fenêtre de grâce', () {
      final exc = ScheduleException(
        id: 'e1',
        teamId: 't1',
        occurrenceDate: '2026-12-12',
        status: ScheduleExceptionStatus.moved,
        movedTo: DateTime(2026, 12, 13, 11),
        reason: 'Pluie samedi',
        updatedAt: updatedAt,
      );

      // Samedi 12 déc à 18h : le match a été déplacé au dimanche 13 à 11h -> toujours cette occurrence !
      final occ = computeUpcomingOccurrence(
        rule: saturdayRule(),
        exceptions: [exc],
        rsvps: [
          RsvpEntry(
            id: 'r1',
            teamId: 't1',
            occurrenceDate: '2026-12-12',
            playerId: 'p1',
            status: RsvpStatus.present,
            updatedAt: updatedAt,
          ),
        ],
        activePlayerIds: const ['p1', 'p2'],
        now: DateTime(2026, 12, 12, 18),
      );
      expect(occ, isNotNull);
      expect(occ!.occurrenceDate, '2026-12-12');
      expect(occ.scheduledDateTime, DateTime(2026, 12, 12, 10));
      expect(occ.effectiveDateTime, DateTime(2026, 12, 13, 11));
      expect(occ.isMoved, isTrue);
      expect(occ.isCancelled, isFalse);
      expect(occ.reason, 'Pluie samedi');
      expect(occ.counts, const RsvpCounts(present: 1, noResponse: 1));

      // Dimanche 13 déc à 12h05 (après durée 60 min) -> passe au samedi 19 déc
      final next = computeUpcomingOccurrence(
        rule: saturdayRule(),
        exceptions: [exc],
        rsvps: const [],
        activePlayerIds: const ['p1'],
        now: DateTime(2026, 12, 13, 12, 5),
      );
      expect(next!.occurrenceDate, '2026-12-19');
      expect(next.isMoved, isFalse);
    });

    test('exception CANCELLED : retourne isCancelled=true avec motif et nextActiveDateTime', () {
      final exc = ScheduleException(
        id: 'e2',
        teamId: 't1',
        occurrenceDate: '2026-12-12',
        status: ScheduleExceptionStatus.cancelled,
        reason: 'Terrain fermé',
        updatedAt: updatedAt,
      );

      final occ = computeUpcomingOccurrence(
        rule: saturdayRule(),
        exceptions: [exc],
        rsvps: const [],
        activePlayerIds: const ['p1'],
        now: DateTime(2026, 12, 10, 12),
      );
      expect(occ, isNotNull);
      expect(occ!.occurrenceDate, '2026-12-12');
      expect(occ.isCancelled, isTrue);
      expect(occ.reason, 'Terrain fermé');
      expect(occ.nextActiveDateTime, DateTime(2026, 12, 19, 10));
    });

    test('gère fin d’année (31 déc → janvier) et année bissextile (29 fév 2028)', () {
      // Mercredi 30 déc 2026 -> Samedi 2 janv 2027
      final newYear = computeUpcomingOccurrence(
        rule: saturdayRule(),
        exceptions: const [],
        rsvps: const [],
        activePlayerIds: const [],
        now: DateTime(2026, 12, 30, 10),
      );
      expect(newYear!.occurrenceDate, '2027-01-02');

      // Lundi 28 fév 2028 (bissextile) avec règle Mardi -> Mardi 29 fév 2028
      final leap = computeUpcomingOccurrence(
        rule: saturdayRule(weekday: DateTime.tuesday, hour: 19, minute: 30),
        exceptions: const [],
        rsvps: const [],
        activePlayerIds: const [],
        now: DateTime(2028, 2, 28, 10),
      );
      expect(leap!.occurrenceDate, '2028-02-29');
      expect(leap.effectiveDateTime, DateTime(2028, 2, 29, 19, 30));
    });

    test('compteurs RSVP excluent les joueurs archivés et les autres équipes/dates', () {
      final occ = computeUpcomingOccurrence(
        rule: saturdayRule(),
        exceptions: const [],
        rsvps: [
          RsvpEntry(
            id: 'r1',
            teamId: 't1',
            occurrenceDate: '2026-12-12',
            playerId: 'p1',
            status: RsvpStatus.present,
            updatedAt: updatedAt,
          ),
          RsvpEntry(
            id: 'r2',
            teamId: 't1',
            occurrenceDate: '2026-12-12',
            playerId: 'p2',
            status: RsvpStatus.maybe,
            updatedAt: updatedAt,
          ),
          RsvpEntry(
            id: 'r3',
            teamId: 't1',
            occurrenceDate: '2026-12-12',
            playerId: 'p3',
            status: RsvpStatus.absent,
            updatedAt: updatedAt,
          ),
          // Joueur archivé (absent de activePlayerIds) -> ignoré
          RsvpEntry(
            id: 'r4',
            teamId: 't1',
            occurrenceDate: '2026-12-12',
            playerId: 'archived',
            status: RsvpStatus.present,
            updatedAt: updatedAt,
          ),
          // Autre équipe -> ignoré
          RsvpEntry(
            id: 'r5',
            teamId: 't2',
            occurrenceDate: '2026-12-12',
            playerId: 'p4',
            status: RsvpStatus.present,
            updatedAt: updatedAt,
          ),
          // Autre date -> ignoré
          RsvpEntry(
            id: 'r6',
            teamId: 't1',
            occurrenceDate: '2026-12-19',
            playerId: 'p4',
            status: RsvpStatus.present,
            updatedAt: updatedAt,
          ),
        ],
        activePlayerIds: const ['p1', 'p2', 'p3', 'p4'],
        now: DateTime(2026, 12, 10, 12),
      );
      expect(
        occ!.counts,
        const RsvpCounts(present: 1, maybe: 1, absent: 1, noResponse: 1),
      );
    });
  });

  group('computeNextActiveOccurrences', () {
    test('retourne N occurrences futures non annulées en sautant les dates annulées', () {
      final list = computeNextActiveOccurrences(
        rule: saturdayRule(),
        exceptions: [
          ScheduleException(
            id: 'e1',
            teamId: 't1',
            occurrenceDate: '2026-12-19',
            status: ScheduleExceptionStatus.cancelled,
            updatedAt: updatedAt,
          ),
          ScheduleException(
            id: 'e2',
            teamId: 't1',
            occurrenceDate: '2026-12-26',
            status: ScheduleExceptionStatus.moved,
            movedTo: DateTime(2026, 12, 27, 15),
            updatedAt: updatedAt,
          ),
        ],
        now: DateTime(2026, 12, 9, 10),
      );

      expect(list.length, 4);
      expect(list.map((o) => o.occurrenceDate).toList(), [
        '2026-12-12',
        '2026-12-26',
        '2027-01-02',
        '2027-01-09',
      ]);
      expect(list[1].isMoved, isTrue);
      expect(list[1].effectiveDateTime, DateTime(2026, 12, 27, 15));
    });
  });

  group('pickReminderMessage', () {
    test('génère des textes funs non vides, déterministes avec Random(seed), pour J-2 et J-1', () {
      final m1 = pickReminderMessage(
        offset: ReminderOffset.twoDaysBefore,
        teamName: 'Les Galactiques',
        timeLabel: '10h00',
        location: 'Urban Soccer',
        random: Random(42),
      );
      final m2 = pickReminderMessage(
        offset: ReminderOffset.twoDaysBefore,
        teamName: 'Les Galactiques',
        timeLabel: '10h00',
        location: 'Urban Soccer',
        random: Random(42),
      );
      expect(m1.title, isNotEmpty);
      expect(m1.body, isNotEmpty);
      expect(m1.title, m2.title);
      expect(m1.body, m2.body);
      expect(m1.body, contains('10h00'));

      final j1 = pickReminderMessage(
        offset: ReminderOffset.oneDayBefore,
        teamName: 'Les Galactiques',
        timeLabel: '10h00',
        random: Random(7),
      );
      expect(j1.title, isNotEmpty);
      expect(j1.body, isNotEmpty);
      expect(j1.body, contains('10h00'));
    });
  });
}
