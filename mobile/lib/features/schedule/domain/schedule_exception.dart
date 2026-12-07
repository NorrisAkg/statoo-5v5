import 'package:freezed_annotation/freezed_annotation.dart';

enum ScheduleExceptionStatus {
  moved('MOVED'),
  cancelled('CANCELLED');

  ScheduleExceptionStatus(this.dbValue);
  final String dbValue;

  static ScheduleExceptionStatus fromDb(String raw) {
    return ScheduleExceptionStatus.values.firstWhere(
      (s) => s.dbValue == raw.toUpperCase(),
      orElse: () => throw ArgumentError('Invalid ScheduleExceptionStatus: $raw'),
    );
  }
}

@immutable
class ScheduleException {
  const ScheduleException({
    required this.id,
    required this.teamId,
    required this.occurrenceDate,
    required this.status,
    required this.updatedAt,
    this.movedTo,
    this.reason,
  });

  factory ScheduleException.fromMap(Map<String, dynamic> map) {
    final rawMovedTo = map['moved_to'] as String?;
    return ScheduleException(
      id: map['id'] as String,
      teamId: map['team_id'] as String,
      occurrenceDate: map['occurrence_date'] as String,
      status: ScheduleExceptionStatus.fromDb(map['status'] as String),
      movedTo: rawMovedTo != null && rawMovedTo.isNotEmpty
          ? DateTime.tryParse(rawMovedTo)
          : null,
      reason: (map['reason'] as String?)?.trim().isEmpty == true
          ? null
          : (map['reason'] as String?)?.trim(),
      updatedAt:
          DateTime.tryParse(map['updated_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  final String id;
  final String teamId;

  /// Original recurrence date key formatted as 'YYYY-MM-DD'.
  final String occurrenceDate;
  final ScheduleExceptionStatus status;
  final DateTime? movedTo;
  final String? reason;
  final DateTime updatedAt;

  Map<String, dynamic> toMap() => {
    'id': id,
    'team_id': teamId,
    'occurrence_date': occurrenceDate,
    'status': status.dbValue,
    'moved_to': movedTo?.toIso8601String(),
    'reason': reason,
    'updated_at': updatedAt.toIso8601String(),
  };

  ScheduleException copyWith({
    String? id,
    String? teamId,
    String? occurrenceDate,
    ScheduleExceptionStatus? status,
    DateTime? movedTo,
    bool clearMovedTo = false,
    String? reason,
    bool clearReason = false,
    DateTime? updatedAt,
  }) {
    return ScheduleException(
      id: id ?? this.id,
      teamId: teamId ?? this.teamId,
      occurrenceDate: occurrenceDate ?? this.occurrenceDate,
      status: status ?? this.status,
      movedTo: clearMovedTo ? null : (movedTo ?? this.movedTo),
      reason: clearReason ? null : (reason ?? this.reason),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ScheduleException &&
      other.id == id &&
      other.teamId == teamId &&
      other.occurrenceDate == occurrenceDate &&
      other.status == status &&
      other.movedTo == movedTo &&
      other.reason == reason &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(
    id,
    teamId,
    occurrenceDate,
    status,
    movedTo,
    reason,
    updatedAt,
  );
}
