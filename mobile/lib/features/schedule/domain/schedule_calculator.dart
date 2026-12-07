import 'rsvp_entry.dart';
import 'schedule_exception.dart';
import 'schedule_rule.dart';
import 'upcoming_occurrence.dart';

String formatOccurrenceDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

DateTime parseOccurrenceDate(String iso) {
  final parts = iso.split('-');
  if (parts.length != 3) {
    throw FormatException('Invalid occurrence_date: $iso');
  }
  return DateTime(
    int.parse(parts[0]),
    int.parse(parts[1]),
    int.parse(parts[2]),
  );
}

DateTime _firstWeekdayOnOrAfter(DateTime date, int weekday) {
  final dayStart = DateTime(date.year, date.month, date.day);
  final delta = (weekday - dayStart.weekday + 7) % 7;
  return DateTime(dayStart.year, dayStart.month, dayStart.day + delta);
}

UpcomingOccurrence? computeUpcomingOccurrence({
  required ScheduleRule? rule,
  required List<ScheduleException> exceptions,
  required List<RsvpEntry> rsvps,
  required List<String> activePlayerIds,
  required DateTime now,
}) {
  if (rule == null || !rule.enabled) return null;

  final exceptionByDate = <String, ScheduleException>{
    for (final e in exceptions)
      if (e.teamId == rule.teamId) e.occurrenceDate: e,
  };

  // Start one week back so a MOVED exception pushed past its original weekday
  // is still discovered while active.
  final weekAnchor = _firstWeekdayOnOrAfter(
    DateTime(now.year, now.month, now.day - 7),
    rule.weekday,
  );

  DateTime? selectedScheduled;
  String? selectedKey;
  ScheduleException? selectedExc;
  DateTime? selectedEffective;

  for (var week = 0; week < 60; week++) {
    final day = DateTime(
      weekAnchor.year,
      weekAnchor.month,
      weekAnchor.day + week * 7,
    );
    final scheduled = DateTime(
      day.year,
      day.month,
      day.day,
      rule.hour,
      rule.minute,
    );
    final key = formatOccurrenceDate(day);
    final exc = exceptionByDate[key];
    final isMoved =
        exc?.status == ScheduleExceptionStatus.moved && exc?.movedTo != null;
    final effective = isMoved ? exc!.movedTo! : scheduled;
    final endWindow = effective.add(Duration(minutes: rule.durationMinutes));

    if (!now.isAfter(endWindow)) {
      selectedScheduled = scheduled;
      selectedKey = key;
      selectedExc = exc;
      selectedEffective = effective;
      break;
    }
  }

  if (selectedScheduled == null ||
      selectedKey == null ||
      selectedEffective == null) {
    return null;
  }

  final isCancelled = selectedExc?.status == ScheduleExceptionStatus.cancelled;
  final isMoved =
      selectedExc?.status == ScheduleExceptionStatus.moved &&
      selectedExc?.movedTo != null;

  DateTime? nextActiveDateTime;
  if (isCancelled) {
    for (var w = 1; w <= 52; w++) {
      final nextDay = DateTime(
        selectedScheduled.year,
        selectedScheduled.month,
        selectedScheduled.day + w * 7,
      );
      final nextKey = formatOccurrenceDate(nextDay);
      final nextExc = exceptionByDate[nextKey];
      if (nextExc?.status == ScheduleExceptionStatus.cancelled) continue;
      nextActiveDateTime =
          nextExc?.status == ScheduleExceptionStatus.moved &&
              nextExc?.movedTo != null
          ? nextExc!.movedTo!
          : DateTime(
              nextDay.year,
              nextDay.month,
              nextDay.day,
              rule.hour,
              rule.minute,
            );
      break;
    }
  }

  final counts = _computeCounts(
    teamId: rule.teamId,
    occurrenceDate: selectedKey,
    rsvps: rsvps,
    activePlayerIds: activePlayerIds,
  );

  return UpcomingOccurrence(
    teamId: rule.teamId,
    occurrenceDate: selectedKey,
    scheduledDateTime: selectedScheduled,
    effectiveDateTime: selectedEffective,
    durationMinutes: rule.durationMinutes,
    location: rule.location,
    isMoved: isMoved,
    isCancelled: isCancelled,
    reason: selectedExc?.reason,
    nextActiveDateTime: nextActiveDateTime,
    counts: counts,
  );
}

List<UpcomingOccurrence> computeNextActiveOccurrences({
  required ScheduleRule? rule,
  required List<ScheduleException> exceptions,
  required DateTime now,
  int count = 4,
}) {
  if (rule == null || !rule.enabled || count <= 0) return const [];

  final exceptionByDate = <String, ScheduleException>{
    for (final e in exceptions)
      if (e.teamId == rule.teamId) e.occurrenceDate: e,
  };

  final weekAnchor = _firstWeekdayOnOrAfter(
    DateTime(now.year, now.month, now.day - 7),
    rule.weekday,
  );

  final results = <UpcomingOccurrence>[];
  for (var week = 0; week < 60 && results.length < count; week++) {
    final day = DateTime(
      weekAnchor.year,
      weekAnchor.month,
      weekAnchor.day + week * 7,
    );
    final scheduled = DateTime(
      day.year,
      day.month,
      day.day,
      rule.hour,
      rule.minute,
    );
    final key = formatOccurrenceDate(day);
    final exc = exceptionByDate[key];
    if (exc?.status == ScheduleExceptionStatus.cancelled) continue;

    final isMoved =
        exc?.status == ScheduleExceptionStatus.moved && exc?.movedTo != null;
    final effective = isMoved ? exc!.movedTo! : scheduled;
    if (!effective.isAfter(now)) continue;

    results.add(
      UpcomingOccurrence(
        teamId: rule.teamId,
        occurrenceDate: key,
        scheduledDateTime: scheduled,
        effectiveDateTime: effective,
        durationMinutes: rule.durationMinutes,
        location: rule.location,
        isMoved: isMoved,
        reason: exc?.reason,
      ),
    );
  }
  return results;
}

RsvpCounts _computeCounts({
  required String teamId,
  required String occurrenceDate,
  required List<RsvpEntry> rsvps,
  required List<String> activePlayerIds,
}) {
  final activeSet = activePlayerIds.toSet();
  final statusByPlayer = <String, RsvpStatus>{};

  for (final rsvp in rsvps) {
    if (rsvp.teamId != teamId || rsvp.occurrenceDate != occurrenceDate) {
      continue;
    }
    if (!activeSet.contains(rsvp.playerId)) continue;
    statusByPlayer[rsvp.playerId] = rsvp.status;
  }

  var present = 0;
  var maybe = 0;
  var absent = 0;
  for (final status in statusByPlayer.values) {
    switch (status) {
      case RsvpStatus.present:
        present++;
      case RsvpStatus.maybe:
        maybe++;
      case RsvpStatus.absent:
        absent++;
    }
  }
  final noResponse = activeSet.length - statusByPlayer.length;
  return RsvpCounts(
    present: present,
    maybe: maybe,
    absent: absent,
    noResponse: noResponse < 0 ? 0 : noResponse,
  );
}
