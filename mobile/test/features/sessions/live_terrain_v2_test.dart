import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/core/widgets/app_card.dart';
import 'package:statoo/features/ranking/application/ranking_providers.dart';
import 'package:statoo/features/ranking/domain/mvp_weights.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/domain/participation.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';
import 'package:statoo/features/sessions/presentation/goal_attribution_sheet.dart';
import 'package:statoo/features/sessions/presentation/session_detail_screen.dart';
import 'package:statoo/features/settings/application/settings_provider.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/team/application/team_provider.dart';
import 'package:statoo/features/team/domain/team_info.dart';

import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart';

class _Group extends ActiveTeamIdNotifier {
  _Group() : super(initialValue: 'g');
  String? get selectedGroup => state;
  set selectedGroup(String? value) => state = value;
}

class _Team extends TeamInfoNotifier {
  @override
  Future<TeamInfo?> build() async => null;
}

class _Weights extends MvpWeightsController {
  @override
  Future<MvpWeights> build() async => MvpWeights.defaults;
}

final _ref = Provider<Ref>((r) => r);

class Recorder extends SessionsController {
  Recorder(super._ref);
  final writes = <Map<String, dynamic>?>[];
  final deletes = <String>[];
  @override
  Future<void> deleteSession(String id) async {
    deletes.add(id);
    throw StateError('Suppression refusée');
  }

  final reverts = <String>[];
  Completer<void>? revertGate;
  @override
  Future<void> revertLive(String id, String entryId) async {
    reverts.add(entryId);
    await revertGate?.future;
  }

  Completer<void>? gate;
  bool fail = false;
  @override
  Future<String?> recordLive(
    String id,
    Map<String, dynamic>? action, {
    String? edit,
  }) async {
    writes.add(action);
    await gate?.future;
    if (fail) throw StateError('Écriture refusée, réessayez');
    return 'event';
  }
}

Session model({bool tournament = false}) => Session(
  id: 's',
  playedAt: DateTime(2026, 12, 21, 20, 30),
  scoreA: 4,
  scoreB: 3,
  winsA: 2,
  winsB: 1,
  sessionType: tournament ? SessionType.tournament3 : SessionType.classic2,
  unassignedGoalsA: 1,
  teamNames: const {
    'A': 'Association sportive des Collines',
    'B': 'Étoile du Nord',
    'C': 'Olympique du Parc',
  },
);
SessionParticipantDetail player(
  String id,
  Team team, {
  String source = 's',
  int goals = 0,
}) => SessionParticipantDetail(
  participation: Participation(
    id: id,
    sessionId: source,
    playerId: id,
    team: team,
    goals: goals,
  ),
  playerName: id,
);

class Harness {
  final root = ProviderContainer();
  late final Recorder recorder = Recorder(root.read(_ref));
  late ProviderContainer scope;
  Session current = model();
  String? active = 's';
  String permission = 'yes';
  String state = 'ok';
  String journal = 'full';
  bool empty = false;
  final sessionGate = Completer<Session?>();
  final playersGate = Completer<List<SessionParticipantDetail>>();
  final journalGate = Completer<List<Map<String, dynamic>>>();
  final List<SessionParticipantDetail> roster = [
    player('Alexandre de La Fontaine', Team.a, goals: 3),
    player('Amir', Team.a),
    player('Boris', Team.b, goals: 3),
    player('Claire', Team.c, goals: 2),
    player('Intrus', Team.a, source: 'other', goals: 999),
  ];
  Future<void> mount(
    WidgetTester t, {
    double width = 393,
    double scale = 1,
    bool dark = false,
  }) async {
    t.view.physicalSize = Size(width, 850);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(root.dispose);
    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('sport_capture'),
        child: ProviderScope(
          retry: (_, _) => null,
          overrides: [
            activeTeamIdProvider.overrideWith(_Group.new),
            activeTeamProvider.overrideWith(_Team.new),
            mvpWeightsProvider.overrideWith(_Weights.new),
            sessionsControllerProvider.overrideWith((r) => recorder),
            minPlayersPerSessionProvider.overrideWith(
              () => MinPlayersNotifier(initialValue: 2),
            ),
            activeSessionIdProvider.overrideWith((r) async => active),
            sessionDetailProvider('s').overrideWith((r) async {
              if (state == 'loading') return await sessionGate.future;
              if (state == 'missing') return null;
              if (state == 'error') throw Exception('PRIVATE_SQL');
              return current;
            }),
            sessionParticipantsProvider('s').overrideWith((r) async {
              if (state == 'playersLoading') return await playersGate.future;
              if (state == 'playersError') throw Exception('PRIVATE_PLAYERS');
              return empty ? [] : roster;
            }),
            liveJournalProvider('s').overrideWith((r) async {
              if (journal == 'loading') return await journalGate.future;
              if (journal == 'error') throw Exception('PRIVATE_JOURNAL');
              return journal == 'empty'
                  ? []
                  : [
                      {
                        'id': 'last',
                        'action': {
                          'type': 'goal',
                          'team': 'A',
                          'player': 'Alexandre de La Fontaine',
                          'delta': 1,
                        },
                      },
                    ];
            }),
            canWriteSessionProvider((domain: 'sport', sessionId: 's'))
                .overrideWith((r) async {
                  if (permission == 'loading') {
                    return await Completer<bool>().future;
                  }
                  if (permission == 'error') throw Exception('PRIVATE_RIGHTS');
                  return permission == 'yes';
                }),
            canWriteSessionProvider((domain: 'finance', sessionId: 's'))
                .overrideWith((r) async => false),
          ],
          child: MaterialApp(
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            builder: (c, child) => MediaQuery(
              data: MediaQuery.of(c)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: const SessionDetailScreen(sessionId: 's'),
          ),
        ),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    scope = ProviderScope.containerOf(
      t.element(find.byType(SessionDetailScreen)),
    );
    if (!['loading', 'playersLoading'].contains(state)) await t.pumpAndSettle();
  }
}

Future<void> reveal(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
}

Future<void> tap(WidgetTester t, Finder f) async {
  await reveal(t, f);
  await t.tap(f);
  await t.pumpAndSettle();
}

ButtonStyleButton button(WidgetTester t, String key) =>
    t.widget<ButtonStyleButton>(find.byKey(ValueKey(key)));
void main() {
  setUpAll(initializeV2Fonts);
  for (final tour in [false, true]) {
    for (final width in [320.0, 393.0, 1280.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final dark in [false, true]) {
          testWidgets(
            'LT01 terrain tour=$tour width=$width scale=$scale dark=$dark',
            (t) async {
              final h = Harness()..current = model(tournament: tour);
              await h.mount(t, width: width, scale: scale, dark: dark);
              expect(find.text('Séance en cours'), findsOneWidget);
              await captureSport(
                t,
                'terrain-$tour-$width-$scale-$dark-opening',
              );
              expect(
                find.byKey(const ValueKey('live-terrain-scoreboard')),
                findsOneWidget,
              );
              expect(find.text('Composition & Équipes'), findsNothing);
              expect(find.byTooltip('Ajouter un but'), findsNothing);
              expect(find.textContaining('Intrus'), findsNothing);
              for (final team in [Team.a, Team.b, if (tour) Team.c]) {
                final f = find.byKey(ValueKey('terrain-goal-${team.name}'));
                await reveal(t, f);
                expect(t.getSize(f).height, greaterThanOrEqualTo(48));
                expect(f.hitTestable(), findsOneWidget);
                await reveal(
                  t,
                  find.ancestor(of: f, matching: find.byType(AppCard)).first,
                );
                await captureSport(
                  t,
                  'terrain-$tour-$width-$scale-$dark-team-${team.name}',
                );
              }
              await reveal(
                t,
                find.text(scale > 1.5 ? 'Séance en cours' : 'Tableau de score'),
              );
              await captureSport(t, 'terrain-$tour-$width-$scale-$dark-score');
              for (final label in [
                'Journal de la séance',
                'Annuler la dernière action',
                'Clôturer la séance',
              ]) {
                await reveal(t, find.text(label));
                expect(find.text(label).hitTestable(), findsOneWidget);
              }
              await captureSport(
                t,
                'terrain-$tour-$width-$scale-$dark-commands',
              );
              await reveal(t, find.text('Effectif et discipline'));
              await captureSport(t, 'terrain-$tour-$width-$scale-$dark-roster');
              for (final e
                  in find.textContaining('Association sportive').evaluate()) {
                final str = (e.widget as Text).data!;
                final p = t.renderObject<RenderParagraph>(
                  find.descendant(
                    of: find.byWidget(e.widget),
                    matching: find.byType(RichText),
                  ),
                );
                final start = str.indexOf('Association');
                expect(
                  p.getBoxesForSelection(
                    TextSelection(baseOffset: start, extentOffset: start + 11),
                  ),
                  hasLength(1),
                );
              }
              expect(t.takeException(), isNull);
            },
          );
        }
      }
    }
  }
  for (final tour in [false, true]) {
    testWidgets('LT02 real counters independent tour=$tour', (t) async {
      final h = Harness()..current = model(tournament: tour);
      await h.mount(t);
      expect(
        find.byKey(const ValueKey('live-terrain-scoreboard')),
        findsOneWidget,
      );
      expect(
        t.widget<Text>(find.byKey(const ValueKey('terrain-value-a'))).data,
        tour ? '2' : '4',
      );
      if (tour) {
        expect(find.text('4 buts'), findsOneWidget);
        expect(find.text('2 buts'), findsOneWidget);
        expect(button(t, 'terrain-win-minus-c').onPressed, isNull);
      }
      expect(find.textContaining('999'), findsNothing);
    });
  }
  for (final team in Team.values) {
    testWidgets('LT03 team goal attribution ${team.name}', (t) async {
      final h = Harness()..current = model(tournament: true);
      await h.mount(t);
      await tap(t, find.byKey(ValueKey('terrain-goal-${team.name}')));
      final id = {
        Team.a: 'Alexandre de La Fontaine',
        Team.b: 'Boris',
        Team.c: 'Claire',
      }[team]!;
      expect(find.textContaining('Intrus'), findsNothing);
      await tap(t, find.byKey(ValueKey('scorer_tile_$id')));
      await tap(t, find.text('But solo (sans passeur)'));
      expect(h.recorder.writes.single, {
        'type': 'goal',
        'team': team.name.toUpperCase(),
        'player': id,
        'assist': null,
        'delta': 1,
      });
    });
  }
  for (final delta in [-1, 1]) {
    testWidgets('LT04 win payload delta=$delta', (t) async {
      final h = Harness()..current = model(tournament: true);
      await h.mount(t);
      await tap(
        t,
        find.byKey(
          ValueKey(delta == 1 ? 'terrain-win-plus-a' : 'terrain-win-minus-a'),
        ),
      );
      expect(h.recorder.writes.single, {
        'type': 'win',
        'team': 'A',
        'delta': delta,
      });
    });
  }
  testWidgets('LT04 shared lock win goal undo close, error and retry', (
    t,
  ) async {
    final h = Harness()..current = model(tournament: true);
    await h.mount(t);
    h.recorder.gate = Completer<void>();
    h.recorder.fail = true;
    final action = button(t, 'terrain-win-plus-a').onPressed!;
    action();
    action();
    await t.pump();
    expect(h.recorder.writes, hasLength(1));
    expect(button(t, 'terrain-goal-b').onPressed, isNull);
    expect(button(t, 'terrain-undo').onPressed, isNull);
    expect(
      find.byKey(const ValueKey('terrain-closing-locked')),
      findsOneWidget,
    );
    h.recorder.gate!.complete();
    await t.pumpAndSettle();
    expect(find.text('Écriture refusée, réessayez'), findsOneWidget);
    h.recorder.gate = null;
    h.recorder.fail = false;
    await tap(t, find.byKey(const ValueKey('terrain-win-plus-a')));
    expect(h.recorder.writes, hasLength(2));
  });
  for (final journal in ['empty', 'loading', 'error']) {
    testWidgets('LT05 journal $journal does not allow unsafe undo', (t) async {
      final h = Harness()..journal = journal;
      await h.mount(t);
      expect(button(t, 'terrain-undo').onPressed, isNull);
      if (journal == 'error') {
        expect(find.textContaining('PRIVATE_'), findsNothing);
        h.journal = 'full';
        await tap(t, find.text('Réessayer le journal'));
        expect(button(t, 'terrain-undo').onPressed, isNotNull);
      }
      if (journal == 'empty') {
        expect(
          find.text('Aucune action enregistrée sur cet appareil'),
          findsOneWidget,
        );
      }
      if (journal == 'loading') {
        expect(find.text('Chargement du journal…'), findsOneWidget);
      }
    });
  }
  for (final permission in ['no', 'loading', 'error']) {
    testWidgets('LT05 read only $permission', (t) async {
      final h = Harness()..permission = permission;
      await h.mount(t);
      expect(
        find.byKey(const ValueKey('live-terrain-scoreboard')),
        findsOneWidget,
      );
      expect(find.textContaining('Lecture seule'), findsOneWidget);
      expect(find.byKey(const ValueKey('terrain-goal-a')), findsNothing);
      expect(find.text('Clôturer la séance'), findsNothing);
      expect(h.recorder.writes, isEmpty);
    });
  }
  testWidgets(
    'LT06 journal shortcut opens timeline and undo uses existing operation',
    (t) async {
      final h = Harness();
      await h.mount(t);
      await tap(t, find.text('Journal de la séance'));
      expect(find.text('Faits de jeu'), findsOneWidget);
      Navigator.of(t.element(find.text('Faits de jeu'))).pop();
      await t.pumpAndSettle();
      await tap(t, find.byKey(const ValueKey('terrain-undo')));
      expect(h.recorder.writes.single, isNull);
    },
  );
  for (final state in ['closed', 'waiting']) {
    testWidgets('LT06 preserves $state flow', (t) async {
      final h = Harness()..active = null;
      if (state == 'closed') {
        h.current = h.current.copyWith(status: SessionStatus.closed);
      }
      await h.mount(t);
      expect(
        find.byKey(const ValueKey('live-terrain-scoreboard')),
        findsNothing,
      );
      final action = find.text(
        state == 'closed' ? 'Rouvrir la séance' : 'Démarrer la séance',
      );
      await t.scrollUntilVisible(
        action,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(action, findsOneWidget);
    });
  }
  for (final state in [
    'loading',
    'playersLoading',
    'missing',
    'error',
    'playersError',
  ]) {
    testWidgets('LT07 data state $state', (t) async {
      final h = Harness()..state = state;
      await h.mount(t);
      expect(
        find.byKey(const ValueKey('live-terrain-scoreboard')),
        findsNothing,
      );
      if (state.endsWith('Loading') || state == 'loading') {
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        return;
      }
      if (state == 'missing') {
        expect(find.text('Séance introuvable.'), findsOneWidget);
        return;
      }
      expect(find.textContaining('PRIVATE_'), findsNothing);
      h.state = 'ok';
      await tap(t, find.text('Réessayer'));
      expect(
        find.byKey(const ValueKey('live-terrain-scoreboard')),
        findsOneWidget,
      );
    });
  }
  testWidgets('LT07 stale discipline sheet cannot mutate another group', (
    t,
  ) async {
    final h = Harness();
    await h.mount(t);
    await tap(t, find.text('Alexandre de La Fontaine'));
    (h.scope.read(activeTeamIdProvider.notifier) as _Group).selectedGroup =
        'other';
    await tap(t, find.text('Carton jaune'));
    expect(h.recorder.writes, isEmpty);
  });
  testWidgets('LT07 late success after group change is not shown', (t) async {
    final h = Harness()..current = model(tournament: true);
    await h.mount(t);
    h.recorder.gate = Completer<void>();
    button(t, 'terrain-win-plus-a').onPressed!();
    await t.pump();
    (h.scope.read(activeTeamIdProvider.notifier) as _Group).selectedGroup =
        'other';
    h.recorder.gate!.complete();
    await t.pumpAndSettle();
    expect(find.text('Enregistré sur cet appareil'), findsNothing);
  });
  testWidgets('LT09 options exclude close and delete while writing', (t) async {
    final h = Harness()..current = model(tournament: true);
    await h.mount(t);
    h.recorder.gate = Completer<void>();
    button(t, 'terrain-win-plus-a').onPressed!();
    await t.pump();
    await t.tap(find.byTooltip('Options de la séance'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('Clôture'), findsNothing);
    expect(find.text('Suppression'), findsNothing);
    Navigator.of(t.element(find.text('Point financier'))).pop();
    h.recorder.gate!.complete();
    await t.pumpAndSettle();
  });
  testWidgets('LT10 revoked permission discards pending goal', (t) async {
    final h = Harness();
    await h.mount(t);
    await tap(t, find.byKey(const ValueKey('terrain-goal-a')));
    h.permission = 'no';
    h.scope.invalidate(
      canWriteSessionProvider((domain: 'sport', sessionId: 's')),
    );
    await t.pumpAndSettle();
    await tap(
      t,
      find.byKey(const ValueKey('scorer_tile_Alexandre de La Fontaine')),
    );
    await tap(t, find.text('But solo (sans passeur)'));
    expect(h.recorder.writes, isEmpty);
  });
  testWidgets('LT11 single goal sheet and cancel without writing', (t) async {
    final h = Harness();
    await h.mount(t);
    final callback = button(t, 'terrain-goal-a').onPressed!;
    callback();
    callback();
    await t.pumpAndSettle();
    expect(find.byType(GoalAttributionSheet), findsOneWidget);
    Navigator.of(t.element(find.byType(GoalAttributionSheet))).pop();
    await t.pumpAndSettle();
    expect(h.recorder.writes, isEmpty);
  });
  testWidgets('LT12 covered route ignores captured win callback', (t) async {
    final h = Harness()..current = model(tournament: true);
    await h.mount(t);
    final callback = button(t, 'terrain-win-plus-a').onPressed!;
    Navigator.of(t.element(find.byType(SessionDetailScreen))).push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Autre écran')),
      ),
    );
    await t.pumpAndSettle();
    callback();
    await t.pumpAndSettle();
    expect(h.recorder.writes, isEmpty);
  });
  testWidgets('LT13 card undo shares write lock until persisted', (t) async {
    final h = Harness()..current = model(tournament: true);
    await h.mount(t);
    await tap(t, find.text('Alexandre de La Fontaine'));
    await tap(t, find.text('Carton jaune'));
    h.recorder.revertGate = Completer<void>();
    await t.tap(find.text('Annuler'));
    await t.pump();
    try {
      expect(h.recorder.reverts, ['event']);
      expect(button(t, 'terrain-goal-a').onPressed, isNull);
      expect(button(t, 'terrain-win-plus-a').onPressed, isNull);
      expect(button(t, 'terrain-undo').onPressed, isNull);
      expect(
        find.byKey(const ValueKey('terrain-closing-locked')),
        findsOneWidget,
      );
    } finally {
      h.recorder.revertGate!.complete();
      await t.pumpAndSettle();
    }
  });
  for (final action in ['close', 'delete']) {
    testWidgets('LT14 captured $action callback rejects pending write', (
      t,
    ) async {
      final h = Harness()..current = model(tournament: true);
      h.current = h.current.copyWith(result: MatchResult.teamA);
      h.roster.removeWhere((p) => p.participation.sessionId != 's');
      await h.mount(t);
      final callback = t
          .widget<PopupMenuButton<String>>(find.byType(PopupMenuButton<String>))
          .onSelected!;
      h.recorder.gate = Completer<void>();
      button(t, 'terrain-win-plus-a').onPressed!();
      await t.pump();
      callback(action);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      try {
        expect(find.byType(AlertDialog), findsNothing);
      } finally {
        h.recorder.gate!.complete();
        await t.pumpAndSettle();
      }
    });
  }
  testWidgets('LT15 card undo ignores another group after creation', (t) async {
    final h = Harness();
    await h.mount(t);
    await tap(t, find.text('Alexandre de La Fontaine'));
    await tap(t, find.text('Carton jaune'));
    final callback = t
        .widget<SnackBarAction>(find.byType(SnackBarAction))
        .onPressed;
    (h.scope.read(activeTeamIdProvider.notifier) as _Group).selectedGroup =
        'other';
    await t.pumpAndSettle();
    callback();
    await t.pumpAndSettle();
    expect(h.recorder.reverts, isEmpty);
  });
  testWidgets(
    'LT16 card undo still works after leaving source route in same group',
    (t) async {
      final h = Harness();
      await h.mount(t);
      await tap(t, find.text('Alexandre de La Fontaine'));
      await tap(t, find.text('Carton jaune'));
      final callback = t
          .widget<SnackBarAction>(find.byType(SnackBarAction))
          .onPressed;
      Navigator.of(t.element(find.byType(SessionDetailScreen))).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Autre écran')),
        ),
      );
      await t.pumpAndSettle();
      callback();
      await t.pumpAndSettle();
      expect(h.recorder.reverts, ['event']);
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('LT17 card undo offers retry instead of racing another write', (
    t,
  ) async {
    final h = Harness()..current = model(tournament: true);
    await h.mount(t);
    await tap(t, find.text('Alexandre de La Fontaine'));
    await tap(t, find.text('Carton jaune'));
    final callback = t
        .widget<SnackBarAction>(find.byType(SnackBarAction))
        .onPressed;
    h.recorder.gate = Completer<void>();
    button(t, 'terrain-win-plus-a').onPressed!();
    await t.pump();
    callback();
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    try {
      expect(h.recorder.reverts, isEmpty);
      expect(find.text('Réessayer'), findsOneWidget);
    } finally {
      h.recorder.gate!.complete();
      await t.pumpAndSettle();
    }
    await tap(t, find.text('Réessayer'));
    expect(h.recorder.reverts, ['event']);
  });
  for (final changed in ['group', 'permission']) {
    testWidgets(
      'LT18 stale delete confirmation blocked after $changed change',
      (t) async {
        final h = Harness();
        await h.mount(t);
        final callback = t
            .widget<PopupMenuButton<String>>(
              find.byType(PopupMenuButton<String>),
            )
            .onSelected!;
        callback('delete');
        await t.pumpAndSettle();
        expect(find.text('Supprimer ce match en cours ?'), findsOneWidget);
        if (changed == 'group') {
          (h.scope.read(
            activeTeamIdProvider.notifier,
          ) as _Group).selectedGroup = 'other';
        } else {
          h.permission = 'no';
          h.scope.invalidate(
            canWriteSessionProvider((domain: 'sport', sessionId: 's')),
          );
        }
        await t.pumpAndSettle();
        await t.tap(find.widgetWithText(FilledButton, 'Supprimer'));
        await t.pumpAndSettle();
        expect(h.recorder.deletes, isEmpty);
      },
    );
  }
  testWidgets('LT20 single tournament goal uses singular unit', (t) async {
    final h = Harness()
      ..current = model(tournament: true)
      ..empty = true;
    await h.mount(t);
    expect(find.text('1 but'), findsOneWidget);
    expect(find.text('0 buts'), findsNWidgets(2));
  });
  testWidgets('LT08 victory action has a single plus icon', (t) async {
    final h = Harness()..current = model(tournament: true);
    await h.mount(t);
    expect(find.widgetWithText(FilledButton, 'Victoire'), findsNWidgets(3));
    expect(find.text('+ Victoire'), findsNothing);
  });
  testWidgets('LT02 absent score and empty roster remain honest', (t) async {
    final h = Harness()
      ..current = model().copyWith(scoreA: null)
      ..empty = true;
    await h.mount(t);
    expect(
      t.widget<Text>(find.byKey(const ValueKey('terrain-value-a'))).data,
      '—',
    );
    expect(find.text('Aucun joueur assigné'), findsOneWidget);
  });
}
