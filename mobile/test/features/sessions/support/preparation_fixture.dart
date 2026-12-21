import 'dart:async';

import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/players/domain/player.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/data/sessions_repository.dart';
import 'package:statoo/features/sessions/domain/participation.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';
import 'package:statoo/features/team/application/team_provider.dart';

final fixtureNow = DateTime(2026, 12, 31, 18, 42);
Player preparationPlayer(String id, {String group = 'a', bool active = true}) =>
    Player(
      id: id,
      teamId: group,
      name:
          {
            'alice': 'Alice',
            'bob': 'Bob',
            'chloe': 'Chloé',
            'extra': 'Dexter',
          }[id] ??
          id,
      isActive: active,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
List<Player> preparationPlayers() => [
  for (final id in ['alice', 'bob', 'chloe', 'extra']) preparationPlayer(id),
  preparationPlayer('archived', active: false),
  preparationPlayer('foreign', group: 'b'),
];
SessionParticipantDetail preparationParticipant(
  String player, {
  String session = 'last',
  Team team = Team.a,
}) => SessionParticipantDetail(
  participation: Participation(
    id: '$session-$player',
    sessionId: session,
    playerId: player,
    team: team,
    goals: 9,
  ),
  playerName: player,
);

class PreparationPlayers extends PlayersNotifier {
  PreparationPlayers(this.players);
  final List<Player> players;
  @override
  Future<List<Player>> build() async {
    ref.watch(activeTeamIdProvider);
    return players;
  }
}

class PreparationRepository implements SessionsRepository {
  final calls = <String>[];
  bool fail = false;
  bool deleted = false;
  Completer<List<SessionSummaryItem>>? historyGate;
  List<SessionSummaryItem> summaries = [
    SessionSummaryItem(
      session: Session(
        id: 'last',
        playedAt: DateTime(2026, 12, 30, 20),
        status: SessionStatus.closed,
      ),
      playerCount: 99,
    ),
  ];
  List<SessionParticipantDetail> participants = [
    for (final id in [
      'alice',
      'bob',
      'chloe',
      'archived',
      'missing',
      'foreign',
    ])
      preparationParticipant(id),
    preparationParticipant('alice'),
    preparationParticipant('extra', session: 'other'),
  ];
  @override
  Future<List<SessionSummaryItem>> getSessionSummaries({
    required String teamId,
    String filter = 'all',
  }) async {
    calls.add('history:$teamId');
    if (fail) throw StateError('PRIVATE');
    return historyGate != null ? await historyGate!.future : summaries;
  }

  @override
  Future<Session?> getSession(String id, {required String teamId}) async {
    calls.add('session:$teamId:$id');
    if (deleted) return null;
    return summaries.where((s) => s.session.id == id).firstOrNull?.session;
  }

  @override
  Future<List<SessionParticipantDetail>> getSessionParticipants(
    String id, {
    required String teamId,
  }) async {
    calls.add('roster:$teamId:$id');
    return participants;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError(
    'Unexpected repository operation: ${invocation.memberName}',
  );
}

class PreparationController extends SessionsController {
  // The parent reference is private; keep the public constructor argument.
  // ignore: matching_super_parameters
  PreparationController(super.ref);
  int calls = 0;
  DateTime? playedAt;
  Map<String, String>? assignments;
  SessionType? type;
  bool? immediately;
  @override
  Future<String> createDraftSession({
    required DateTime playedAt,
    required bool isRanked,
    required bool allowUnevenTeams,
    required Map<String, String> playerTeamAssignments,
    SessionType sessionType = SessionType.classic2,
    int drawPoints = 1,
    bool startImmediately = true,
    Map<String, String> teamNames = const {},
    Map<String, int> teamColors = const {},
    String? occurrenceId,
  }) async {
    calls++;
    this.playedAt = playedAt;
    assignments = Map.of(playerTeamAssignments);
    type = sessionType;
    immediately = startImmediately;
    return 'created';
  }
}
