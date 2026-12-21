import '../../players/domain/player.dart';
import 'session.dart';
import 'session_summary.dart';

/// Ephemeral read model; no new storage or scheduling rule.
typedef PreviousRoster = ({
  String sessionId,
  DateTime playedAt,
  Set<String> playerIds,
});

DateTime preparationDay(DateTime now, {required bool tomorrow}) =>
    DateTime(now.year, now.month, now.day + (tomorrow ? 1 : 0));

Session? latestPlayedSession(Iterable<Session> sessions, DateTime now) {
  final played =
      sessions
          .where(
            (session) =>
                session.id.trim().isNotEmpty &&
                session.status == SessionStatus.closed &&
                !session.playedAt.isAfter(now),
          )
          .toList()
        ..sort((a, b) {
          final date = b.playedAt.compareTo(a.playedAt);
          return date != 0 ? date : b.id.compareTo(a.id);
        });
  return played.firstOrNull;
}

Set<String> eligiblePreviousPlayers(
  String group,
  String session,
  List<Player> players,
  List<SessionParticipantDetail> participants,
) {
  final active = players
      .where((p) => p.teamId == group && p.isActive && p.id.isNotEmpty)
      .map((p) => p.id)
      .toSet();
  return Set.unmodifiable(
    participants
        .where(
          (p) =>
              p.participation.sessionId == session &&
              active.contains(p.participation.playerId),
        )
        .map((p) => p.participation.playerId),
  );
}
