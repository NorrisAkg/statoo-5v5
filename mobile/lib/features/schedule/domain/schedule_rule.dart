import 'package:freezed_annotation/freezed_annotation.dart';

@immutable
class ScheduleRule {
  const ScheduleRule({
    required this.teamId,
    required this.weekday,
    required this.hour,
    required this.minute,
    required this.updatedAt,
    this.durationMinutes = 60,
    this.location,
    this.enabled = true,
  }) : assert(weekday >= 1 && weekday <= 7, 'weekday must be 1..7'),
       assert(hour >= 0 && hour <= 23, 'hour must be 0..23'),
       assert(minute >= 0 && minute <= 59, 'minute must be 0..59'),
       assert(
         durationMinutes >= 15 && durationMinutes <= 360,
         'durationMinutes must be 15..360',
       );

  factory ScheduleRule.fromMap(Map<String, dynamic> map) {
    final rawEnabled = map['enabled'];
    final enabled = rawEnabled is bool
        ? rawEnabled
        : rawEnabled is! num || rawEnabled != 0;
    return ScheduleRule(
      teamId: map['team_id'] as String,
      weekday: (map['weekday'] as num).toInt(),
      hour: (map['hour'] as num).toInt(),
      minute: (map['minute'] as num).toInt(),
      durationMinutes: (map['duration_minutes'] as num?)?.toInt() ?? 60,
      location: (map['location'] as String?)?.trim().isEmpty == true
          ? null
          : (map['location'] as String?)?.trim(),
      enabled: enabled,
      updatedAt:
          DateTime.tryParse(map['updated_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  final String teamId;

  /// ISO-8601 weekday: 1 = Monday .. 7 = Sunday.
  final int weekday;
  final int hour;
  final int minute;
  final int durationMinutes;
  final String? location;
  final bool enabled;
  final DateTime updatedAt;

  static const _weekdayLabels = [
    '',
    'Lundi',
    'Mardi',
    'Mercredi',
    'Jeudi',
    'Vendredi',
    'Samedi',
    'Dimanche',
  ];

  String get weekdayLabelFr => _weekdayLabels[weekday];

  String get formattedTime =>
      '${hour.toString().padLeft(2, '0')}h${minute.toString().padLeft(2, '0')}';

  Map<String, dynamic> toMap() => {
    'team_id': teamId,
    'weekday': weekday,
    'hour': hour,
    'minute': minute,
    'duration_minutes': durationMinutes,
    'location': location,
    'enabled': enabled ? 1 : 0,
    'updated_at': updatedAt.toIso8601String(),
  };

  ScheduleRule copyWith({
    String? teamId,
    int? weekday,
    int? hour,
    int? minute,
    int? durationMinutes,
    String? location,
    bool clearLocation = false,
    bool? enabled,
    DateTime? updatedAt,
  }) {
    return ScheduleRule(
      teamId: teamId ?? this.teamId,
      weekday: weekday ?? this.weekday,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      location: clearLocation ? null : (location ?? this.location),
      enabled: enabled ?? this.enabled,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ScheduleRule &&
      other.teamId == teamId &&
      other.weekday == weekday &&
      other.hour == hour &&
      other.minute == minute &&
      other.durationMinutes == durationMinutes &&
      other.location == location &&
      other.enabled == enabled &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(
    teamId,
    weekday,
    hour,
    minute,
    durationMinutes,
    location,
    enabled,
    updatedAt,
  );
}
