import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../players/application/players_provider.dart';
import '../../team/application/team_provider.dart';
import '../domain/session.dart';
import '../domain/session_preparation.dart';
import 'sessions_provider.dart';

export '../domain/session_preparation.dart' show PreviousRoster;

final preparationClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

// Riverpod 3 exposes autoDispose through this factory; keep its inferred provider type.
// ignore: specify_nonobvious_property_types
final previousRosterProvider = FutureProvider.autoDispose<PreviousRoster?>((
  ref,
) async {
  final group = ref.watch(activeTeamIdProvider);
  if (group == null) return null;
  final repository = ref.watch(sessionsRepositoryProvider);
  final now = ref.watch(preparationClockProvider)();
  final (history, players) = await (
    ref.watch(allSessionsProvider.future),
    ref.watch(playersListProvider.future),
  ).wait;
  if (!ref.mounted) return null;
  final latest = latestPlayedSession(history.map((s) => s.session), now);
  if (latest == null) return null;
  // Revalidate against the tenant-scoped repository before reading any roster.
  final session = await repository.getSession(latest.id, teamId: group);
  if (!ref.mounted ||
      session == null ||
      session.id != latest.id ||
      session.status != SessionStatus.closed ||
      session.playedAt != latest.playedAt ||
      session.playedAt.isAfter(now)) {
    return null;
  }
  final participants = await repository.getSessionParticipants(
    session.id,
    teamId: group,
  );
  if (!ref.mounted) return null;
  return (
    sessionId: session.id,
    playedAt: session.playedAt,
    playerIds: eligiblePreviousPlayers(
      group,
      session.id,
      players,
      participants,
    ),
  );
});
