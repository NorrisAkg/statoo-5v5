import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/domain/participation.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';
import 'package:statoo/features/sessions/presentation/goal_attribution_sheet.dart';
import 'package:statoo/features/sessions/presentation/live_stats_panel.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/shared/data/shared_service.dart';
import 'package:statoo/features/team/application/team_provider.dart';

const attributionLongName =
    'Jean-Baptiste du quartier particulièrement célèbre';
SessionParticipantDetail attributionPlayer(
  String id,
  Team team, {
  String session = 's',
  String? name,
  int goals = 0,
  int assists = 0,
}) => SessionParticipantDetail(
  participation: Participation(
    id: id,
    sessionId: session,
    playerId: 'player-$id',
    team: team,
    goals: goals,
    assists: assists,
  ),
  playerName: name ?? id,
);
SharedService attributionService() => SharedService(AppDatabase.instance)
  ..baseUrl = 'https://qa.invalid'
  ..token = 'qa-token'
  ..identity = {
    'group_id': 'g',
    'account': {
      'id': 'qa-account',
      'roles': ['ADMIN'],
    },
  };

class AttributionConnection extends Notifier<SharedService> {
  @override
  SharedService build() {
    final service = attributionService();
    ref.onDispose(service.dispose);
    return service;
  }

  void replace() {
    final service = attributionService();
    ref.onDispose(service.dispose);
    state = service;
  }
}

final attributionConnection =
    NotifierProvider<AttributionConnection, SharedService>(
      AttributionConnection.new,
    );

class AttributionGroup extends ActiveTeamIdNotifier {
  AttributionGroup() : super(initialValue: 'g');
  void change() => state = 'other';
}

class AttributionRecorder extends SessionsController {
  AttributionRecorder(super._ref);
  final actions = <Map<String, dynamic>?>[];
  final edits = <String?>[];
  Completer<void>? gate;
  bool fail = false;
  @override
  Future<String?> recordLive(
    String id,
    Map<String, dynamic>? action, {
    String? edit,
  }) async {
    actions.add(action);
    edits.add(edit);
    await gate?.future;
    if (fail) throw Exception('PRIVATE_QA_FAILURE');
    return 'entry';
  }
}

class AttributionHarness {
  AttributionHarness({
    this.team = Team.a,
    this.terrain = true,
    this.board = false,
    this.direct = false,
    this.initialScorer,
    this.editing = false,
  }) {
    session = Session(
      id: 's',
      playedAt: DateTime(2026, 12, 31),
      scoreA: 12,
      scoreB: 9,
      sessionType: team == Team.c || board
          ? SessionType.tournament3
          : SessionType.classic2,
      winsA: 3,
      winsB: 2,
      winsC: 1,
      teamNames: const {
        'A': 'Association sportive du grand quartier',
        'B': 'Union des Collines',
        'C': 'Sporting du Port',
      },
    );
    roster = [
      attributionPlayer(
        'long',
        team,
        name: attributionLongName,
        goals: 2,
        assists: 1,
      ),
      attributionPlayer('Boris', team),
      attributionPlayer('Chloé', team, assists: 2),
      attributionPlayer('Dina', team),
      attributionPlayer('Émile', team),
      attributionPlayer('Foreign', team, session: 'other'),
      attributionPlayer('Other team', team == Team.a ? Team.b : Team.a),
    ];
  }
  final Team team;
  final bool terrain;
  final bool board;
  final bool direct;
  final bool editing;
  final String? initialScorer;
  late Session session;
  late List<SessionParticipantDetail> roster;
  late ProviderContainer container;
  late AttributionRecorder recorder;
  final changes = ValueNotifier<int>(0);
  bool editable = true;
  int completed = 0;
  Map<String, dynamic>? result;
  Future<void> mount(
    WidgetTester t, {
    double width = 393,
    double scale = 1,
    bool dark = false,
    double height = 852,
  }) async {
    t.view.physicalSize = Size(width, height);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        activeTeamIdProvider.overrideWith(AttributionGroup.new),
        sharedServiceProvider.overrideWith(
          (r) => r.watch(attributionConnection),
        ),
        sessionsControllerProvider.overrideWith(
          (r) => recorder = AttributionRecorder(r),
        ),
        liveJournalProvider.overrideWith(
          (r, id) async => id != 's'
              ? []
              : [
                  {
                    'id': 'old',
                    'action': {
                      'type': 'goal',
                      'team': team.name.toUpperCase(),
                      'player': 'long',
                      'assist': 'Boris',
                      'delta': 1,
                    },
                  },
                ],
        ),
      ],
    );
    container.read(sessionsControllerProvider);
    addTearDown(container.dispose);
    addTearDown(changes.dispose);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: RepaintBoundary(
          key: const ValueKey('sport_capture'),
          child: MaterialApp(
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(
              body: ValueListenableBuilder<int>(
                valueListenable: changes,
                builder: (context, _, _) => SingleChildScrollView(
                  child: direct
                      ? Builder(
                          builder: (context) => FilledButton(
                            onPressed: () async {
                              result = await showGoalAttributionSheet(
                                context: context,
                                team: team,
                                teamName:
                                    session.teamNames[team.name.toUpperCase()]!,
                                teamColor: Colors.blue,
                                players: roster,
                                initialScorer: initialScorer,
                                editing: editing,
                              );
                              completed++;
                            },
                            child: const Text('Ouvrir'),
                          ),
                        )
                      : board
                      ? LiveWinsBoard(
                          session: session,
                          editable: editable,
                          players: roster,
                        )
                      : LiveStatsPanel(
                          session: session,
                          editable: editable,
                          players: roster,
                          terrainMode: terrain,
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  void refresh() => changes.value++;
  void changeConnection(String part) {
    final s = container.read(attributionConnection);
    switch (part) {
      case 'service':
        container.read(attributionConnection.notifier).replace();
      case 'identity':
        s.identity = Map.of(s.identity!);
      case 'account':
        (s.identity!['account'] as Map)['id'] = 'other-account';
      case 'token':
        s.token = 'renewed-qa-token';
      case 'url':
        s.baseUrl = 'https://other-qa.invalid';
      case 'remote-group':
        s.identity!['group_id'] = 'other';
    }
  }

  Future<void> open(WidgetTester t) async {
    if (direct) {
      await attributionTap(t, find.text('Ouvrir'));
      return;
    }
    if (board) {
      await attributionTap(
        t,
        find.byKey(ValueKey('tournament_goal_${team.name}')),
      );
      return;
    }
    await attributionTap(
      t,
      find.byKey(
        ValueKey(
          terrain
              ? 'terrain-goal-${team.name}'
              : 'live_goal_trigger_${team.name}',
        ),
      ),
    );
  }
}

Future<void> attributionReveal(
  WidgetTester t,
  Finder f, {
  bool settle = true,
}) async {
  if (f.evaluate().isEmpty) {
    await t.scrollUntilVisible(
      f,
      180,
      scrollable: find.byType(Scrollable).last,
    );
  }
  await Scrollable.ensureVisible(t.element(f), alignment: .5);
  if (settle) {
    await t.pumpAndSettle();
  } else {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> attributionTap(
  WidgetTester t,
  Finder f, {
  bool settle = true,
}) async {
  await attributionReveal(t, f, settle: settle);
  await t.tap(f);
  if (settle) {
    await t.pumpAndSettle();
  } else {
    await t.pump();
  }
}
