import 'package:freezed_annotation/freezed_annotation.dart';

@immutable
class RsvpCounts {
  const RsvpCounts({
    this.present = 0,
    this.maybe = 0,
    this.absent = 0,
    this.noResponse = 0,
  });

  final int present;
  final int maybe;
  final int absent;
  final int noResponse;

  int get totalResponded => present + maybe + absent;
  int get totalActive => totalResponded + noResponse;

  @override
  bool operator ==(Object other) =>
      other is RsvpCounts &&
      other.present == present &&
      other.maybe == maybe &&
      other.absent == absent &&
      other.noResponse == noResponse;

  @override
  int get hashCode => Object.hash(present, maybe, absent, noResponse);
}

@immutable
class UpcomingOccurrence {
  const UpcomingOccurrence({
    required this.teamId,
    required this.occurrenceDate,
    required this.scheduledDateTime,
    required this.effectiveDateTime,
    required this.durationMinutes,
    this.location,
    this.isMoved = false,
    this.isCancelled = false,
    this.reason,
    this.nextActiveDateTime,
    this.counts = const RsvpCounts(),
  });

  final String teamId;

  /// Original recurrence date key formatted as 'YYYY-MM-DD'.
  final String occurrenceDate;
  final DateTime scheduledDateTime;
  final DateTime effectiveDateTime;
  final int durationMinutes;
  final String? location;
  final bool isMoved;
  final bool isCancelled;
  final String? reason;

  /// When [isCancelled] is true, the date/time of the next non-cancelled match.
  final DateTime? nextActiveDateTime;
  final RsvpCounts counts;

  @override
  bool operator ==(Object other) =>
      other is UpcomingOccurrence &&
      other.teamId == teamId &&
      other.occurrenceDate == occurrenceDate &&
      other.scheduledDateTime == scheduledDateTime &&
      other.effectiveDateTime == effectiveDateTime &&
      other.durationMinutes == durationMinutes &&
      other.location == location &&
      other.isMoved == isMoved &&
      other.isCancelled == isCancelled &&
      other.reason == reason &&
      other.nextActiveDateTime == nextActiveDateTime &&
      other.counts == counts;

  @override
  int get hashCode => Object.hash(
    teamId,
    occurrenceDate,
    scheduledDateTime,
    effectiveDateTime,
    durationMinutes,
    location,
    isMoved,
    isCancelled,
    reason,
    nextActiveDateTime,
    counts,
  );
}
