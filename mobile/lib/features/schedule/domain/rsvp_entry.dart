import 'package:freezed_annotation/freezed_annotation.dart';

enum RsvpStatus {
  present('PRESENT', 'Présent'),
  maybe('MAYBE', 'Peut-être'),
  absent('ABSENT', 'Absent');

  RsvpStatus(this.dbValue, this.labelFr);
  final String dbValue;
  final String labelFr;

  static RsvpStatus fromDb(String raw) {
    return RsvpStatus.values.firstWhere(
      (s) => s.dbValue == raw.toUpperCase(),
      orElse: () => throw ArgumentError('Invalid RsvpStatus: $raw'),
    );
  }
}

@immutable
class RsvpEntry {
  const RsvpEntry({
    required this.id,
    required this.teamId,
    required this.occurrenceDate,
    required this.playerId,
    required this.status,
    required this.updatedAt,
    this.updatedBy,
  });

  factory RsvpEntry.fromMap(Map<String, dynamic> map) {
    return RsvpEntry(
      id: map['id'] as String,
      teamId: map['team_id'] as String,
      occurrenceDate: map['occurrence_date'] as String,
      playerId: map['player_id'] as String,
      status: RsvpStatus.fromDb(map['status'] as String),
      updatedBy: map['updated_by'] as String?,
      updatedAt:
          DateTime.tryParse(map['updated_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  final String id;
  final String teamId;
  final String occurrenceDate;
  final String playerId;
  final RsvpStatus status;
  final String? updatedBy;
  final DateTime updatedAt;

  Map<String, dynamic> toMap() => {
    'id': id,
    'team_id': teamId,
    'occurrence_date': occurrenceDate,
    'player_id': playerId,
    'status': status.dbValue,
    'updated_by': updatedBy,
    'updated_at': updatedAt.toIso8601String(),
  };

  RsvpEntry copyWith({
    String? id,
    String? teamId,
    String? occurrenceDate,
    String? playerId,
    RsvpStatus? status,
    String? updatedBy,
    DateTime? updatedAt,
  }) {
    return RsvpEntry(
      id: id ?? this.id,
      teamId: teamId ?? this.teamId,
      occurrenceDate: occurrenceDate ?? this.occurrenceDate,
      playerId: playerId ?? this.playerId,
      status: status ?? this.status,
      updatedBy: updatedBy ?? this.updatedBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RsvpEntry &&
      other.id == id &&
      other.teamId == teamId &&
      other.occurrenceDate == occurrenceDate &&
      other.playerId == playerId &&
      other.status == status &&
      other.updatedBy == updatedBy &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(
    id,
    teamId,
    occurrenceDate,
    playerId,
    status,
    updatedBy,
    updatedAt,
  );
}
