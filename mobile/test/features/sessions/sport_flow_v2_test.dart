import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/domain/participation.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';
import 'package:statoo/features/sessions/presentation/goal_attribution_sheet.dart';
import 'package:statoo/features/sessions/presentation/live_stats_panel.dart';
import 'package:statoo/features/team/application/team_provider.dart';

import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart';

final _ref = Provider<Ref>((ref) => ref);

class Recorder extends SessionsController {
  Recorder(super._ref);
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
    if (fail) throw StateError('Écriture refusée, réessayez');
    return 'entry';
  }
}

SessionParticipantDetail player(String id, Team team, {String session = 's'}) =>
    SessionParticipantDetail(
      participation: Participation(
        id: id,
        sessionId: session,
        playerId: id,
        team: team,
      ),
      playerName: id,
    );

void main() {
  setUpAll(initializeV2Fonts);
  late ProviderContainer container;
  late Recorder recorder;
  final session = Session(
    id: 's',
    playedAt: DateTime(2026),
    scoreA: 0,
    scoreB: 0,
  );
  final roster = [
    player('Alice', Team.a),
    player('Amir', Team.a),
    player('Bob', Team.b),
    player('Boris', Team.b),
    player('Claire', Team.c),
    player('Cyril', Team.c),
    player('Foreign', Team.a, session: 'other'),
  ];
  setUp(() {
    container = ProviderContainer();
    recorder = Recorder(container.read(_ref));
  });
  tearDown(() => container.dispose());
  Widget harness({
    bool tournament = false,
    bool editable = true,
    bool board = false,
    double scale = 1,
    bool dark = true,
  }) => UncontrolledProviderScope(
    container: container,
    child: ProviderScope(
      overrides: [
        activeTeamIdProvider.overrideWith(
          () => ActiveTeamIdNotifier(initialValue: 'g'),
        ),
        sessionsControllerProvider.overrideWith((ref) => recorder),
        liveJournalProvider('s').overrideWith(
          (ref) async => [
            {
              'id': 'old',
              'action': {
                'type': 'goal',
                'team': 'B',
                'player': 'Bob',
                'assist': 'Boris',
                'delta': 1,
              },
            },
          ],
        ),
      ],
      child: MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: board
                ? LiveWinsBoard(
                    session: session.copyWith(
                      sessionType: SessionType.tournament3,
                      teamNames: const {
                        'A': 'Association sportive du grand quartier',
                        'B': 'Union des Collines',
                        'C': 'Sporting du Port',
                      },
                      unassignedGoalsA: 2,
                    ),
                    players: roster,
                    editable: editable,
                  )
                : LiveStatsPanel(
                    session: tournament
                        ? session.copyWith(sessionType: SessionType.tournament3)
                        : session,
                    players: roster,
                    editable: editable,
                  ),
          ),
        ),
      ),
    ),
  );
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('SP02/05 team entry filters both team and session', (
    tester,
  ) async {
    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const Key('live_goal_trigger_a')));
    expect(find.byKey(const Key('scorer_tile_Alice')), findsOneWidget);
    expect(find.byKey(const Key('scorer_tile_Bob')), findsNothing);
    expect(find.byKey(const Key('scorer_tile_Foreign')), findsNothing);
    await tap(tester, find.byKey(const Key('scorer_tile_Alice')));
    expect(recorder.actions, isEmpty);
    expect(find.byKey(const Key('assist_tile_Alice')), findsNothing);
    await tap(tester, find.byKey(const Key('assist_tile_Amir')));
    expect(recorder.actions.single, {
      'type': 'goal',
      'team': 'A',
      'player': 'Alice',
      'assist': 'Amir',
      'delta': 1,
    });
  });
  testWidgets(
    'SP03 player shortcut uses shared assist step and can change scorer',
    (tester) async {
      await tester.pumpWidget(harness());
      await tester.pumpAndSettle();
      await tap(tester, find.byTooltip('Ajouter un but pour Alice'));
      expect(find.byType(GoalAttributionSheet), findsOneWidget);
      expect(find.text('But de Alice !'), findsOneWidget);
      await tap(tester, find.text('Changer de buteur'));
      await tap(tester, find.byKey(const Key('scorer_tile_Amir')));
      await tap(tester, find.text('But solo (sans passeur)'));
      expect(recorder.actions.single?['player'], 'Amir');
      expect(recorder.actions.single?['assist'], isNull);
    },
  );
  testWidgets('SP03 edit uses event team and scorer, preserves edit target', (
    tester,
  ) async {
    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
    await tap(tester, find.text('Modifier ce but'));
    expect(find.byType(GoalAttributionSheet), findsOneWidget);
    expect(find.text('But de Bob !'), findsOneWidget);
    await tap(tester, find.text('Changer de buteur'));
    expect(find.byKey(const Key('scorer_tile_Alice')), findsNothing);
    await tap(tester, find.byKey(const Key('scorer_tile_Boris')));
    await tap(tester, find.byKey(const Key('assist_tile_Bob')));
    expect(recorder.edits.single, 'old');
    expect(recorder.actions.single?['team'], 'B');
    expect(recorder.actions.single?['player'], 'Boris');
  });
  for (final special in ['goal_csc_button', 'goal_unattributed_button']) {
    testWidgets('SP04 $special skips assist, writes once', (tester) async {
      await tester.pumpWidget(harness());
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const Key('live_goal_trigger_a')));
      await tap(tester, find.byKey(Key(special)));
      expect(recorder.actions, hasLength(1));
      expect(recorder.actions.single?['player'], isNull);
      expect(recorder.actions.single?['assist'], isNull);
      expect(
        recorder.actions.single?['ownGoal'],
        special == 'goal_csc_button' ? true : null,
      );
    });
  }
  testWidgets('SP04 cancellation and back discard partial scorer', (
    tester,
  ) async {
    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const Key('live_goal_trigger_a')));
    await tap(tester, find.byKey(const Key('scorer_tile_Alice')));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(recorder.actions, isEmpty);
    await tap(tester, find.byKey(const Key('live_goal_trigger_a')));
    expect(find.byKey(const Key('scorer_tile_Alice')), findsOneWidget);
  });
  testWidgets('SP04 explicit cancellation from assist step does not write', (
    tester,
  ) async {
    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Ajouter un but pour Alice'));
    await tap(tester, find.text('Annuler'));
    expect(recorder.actions, isEmpty);
    expect(find.byType(GoalAttributionSheet), findsNothing);
  });
  testWidgets('SP06 repeated opener creates one modal', (tester) async {
    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
    final button = tester.widget<OutlinedButton>(
      find.descendant(
        of: find.byTooltip('Ajouter un but'),
        matching: find.byType(OutlinedButton),
      ),
    );
    button.onPressed!();
    button.onPressed!();
    await tester.pumpAndSettle();
    expect(
      find.byType(GoalAttributionSheet, skipOffstage: false),
      findsOneWidget,
    );
  });
  testWidgets('SP06 double assist validation cannot pop the session route', (
    tester,
  ) async {
    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Ajouter un but pour Alice'));
    final choice = tester.widget<InkWell>(
      find.descendant(
        of: find.byKey(const Key('assist_tile_Amir')),
        matching: find.byType(InkWell),
      ),
    );
    choice.onTap!();
    choice.onTap!();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(LiveStatsPanel), findsOneWidget);
    expect(recorder.actions, hasLength(1));
  });
  testWidgets('SP06 write failure is visible and retry works', (tester) async {
    recorder.fail = true;
    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const Key('live_goal_trigger_a')));
    await tap(tester, find.byKey(const Key('goal_unattributed_button')));
    expect(find.text('Écriture refusée, réessayez'), findsOneWidget);
    recorder.fail = false;
    await tap(tester, find.byKey(const Key('live_goal_trigger_a')));
    await tap(tester, find.byKey(const Key('goal_unattributed_button')));
    expect(recorder.actions, hasLength(2));
    expect(find.text('Enregistré sur cet appareil'), findsOneWidget);
  });
  testWidgets(
    'SP07 session permission changes while modal open discard result',
    (tester) async {
      await tester.pumpWidget(harness());
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const Key('live_goal_trigger_a')));
      await tester.pumpWidget(harness(editable: false));
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(const Key('goal_unattributed_button')));
      expect(recorder.actions, isEmpty);
    },
  );
  testWidgets('SP07 group changes while modal open discard result', (
    tester,
  ) async {
    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const Key('live_goal_trigger_a')));
    final scope = ProviderScope.containerOf(
      tester.element(find.byType(LiveStatsPanel)),
    );
    scope.read(activeTeamIdProvider.notifier).state = 'other';
    await tap(tester, find.byKey(const Key('goal_unattributed_button')));
    expect(recorder.actions, isEmpty);
  });
  for (final editable in [false, true]) {
    testWidgets('SP08 tournament team goal commands editable=$editable', (
      tester,
    ) async {
      await tester.pumpWidget(harness(board: true, editable: editable));
      await tester.pumpAndSettle();
      for (final team in Team.values) {
        final command = find.byKey(Key('tournament_goal_${team.name}'));
        expect(command, editable ? findsOneWidget : findsNothing);
        if (!editable) continue;
        await tap(tester, command);
        expect(find.byType(GoalAttributionSheet), findsOneWidget);
        await tap(tester, find.byKey(const Key('goal_unattributed_button')));
        expect(recorder.actions.last?['team'], team.name.toUpperCase());
        expect(recorder.actions.last?['type'], 'goal');
      }
    });
  }
  testWidgets(
    'SP08 grouped tournament commands include goals and explicit victories',
    (tester) async {
      await tester.pumpWidget(harness(board: true));
      await tester.pumpAndSettle();
      expect(find.text('+ Victoire'), findsNWidgets(3));
      expect(find.text('2 but(s)'), findsOneWidget);
      final minus = find.byWidgetPredicate(
        (w) =>
            w is IconButton &&
            (w.tooltip?.startsWith('Retirer une victoire') ?? false),
      );
      for (final w in tester.widgetList<IconButton>(minus)) {
        expect(w.onPressed, isNull);
      }
      await tap(tester, find.byKey(const Key('tournament_win_a')));
      expect(recorder.actions.single, {'type': 'win', 'team': 'A', 'delta': 1});
    },
  );
  testWidgets('SP06 pending write blocks duplicate saves and undo', (
    tester,
  ) async {
    recorder.gate = Completer<void>();
    await tester.pumpWidget(harness());
    await tester.pumpAndSettle();
    await tap(tester, find.byKey(const Key('live_goal_trigger_a')));
    await tester.ensureVisible(
      find.byKey(const Key('goal_unattributed_button')),
    );
    await tester.tap(find.byKey(const Key('goal_unattributed_button')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(recorder.actions, hasLength(1));
    final undo = tester.widget<OutlinedButton>(
      find.widgetWithText(OutlinedButton, 'Annuler la dernière action'),
    );
    expect(undo.onPressed, isNull);
    recorder.gate!.complete();
    await tester.pumpAndSettle();
    expect(recorder.actions, hasLength(1));
  });
  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final dark in [false, true]) {
        testWidgets('SP17 shared shortcut $width/$scale/$dark', (tester) async {
          tester.view.physicalSize = Size(width, 852);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(
            RepaintBoundary(
              key: const ValueKey('sport_capture'),
              child: harness(board: true, scale: scale, dark: dark),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('tournament_goal_c')), findsOneWidget);
          expect(tester.takeException(), isNull);
          await captureSport(tester, 'tournoi-$width-$scale-$dark');
          await tap(tester, find.byKey(const Key('tournament_goal_a')));
          await captureSport(tester, 'buteur-$width-$scale-$dark');
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          await tester.pumpWidget(
            RepaintBoundary(
              key: const ValueKey('sport_capture'),
              child: harness(scale: scale, dark: dark),
            ),
          );
          await tester.pumpAndSettle();
          await tap(tester, find.byTooltip('Ajouter un but pour Alice'));
          expect(find.byType(GoalAttributionSheet), findsOneWidget);
          expect(tester.takeException(), isNull);
          final title = tester.renderObject<RenderParagraph>(
            find.text('But de Alice !'),
          );
          expect(
            title.getBoxesForSelection(
              const TextSelection(baseOffset: 7, extentOffset: 12),
            ),
            hasLength(1),
            reason: 'Le prénom Alice doit rester entier, sans être chassé par Changer',
          );
          await captureSport(tester, 'passeur-$width-$scale-$dark');
          await tap(tester, find.text('But solo (sans passeur)'));
          expect(recorder.actions.single?['player'], 'Alice');
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
