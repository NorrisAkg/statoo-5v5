import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/home/presentation/home_screen.dart';
import 'package:statoo/features/home/presentation/home_session_result.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/ranking/application/ranking_providers.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/domain/participation.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';
import 'package:statoo/features/sessions/domain/team_appearance.dart';
import 'package:statoo/features/stats/application/stats_providers.dart';
import 'package:statoo/features/team/application/team_provider.dart';

import '../../support/v2_layout_fixtures.dart';

Session game({
  bool tournament = false,
  bool active = false,
  int? score = 5,
  bool emptyNames = false,
}) => Session(
  id: 'result',
  playedAt: DateTime(2026, 12, 9, 20, 30),
  status: active ? SessionStatus.draft : SessionStatus.closed,
  sessionType: tournament ? SessionType.tournament3 : SessionType.classic2,
  teamNames: emptyNames
      ? const {}
      : const {
          'A': 'Union des Collines',
          'B': 'Olympique du Parc',
          'C': 'Association sportive du mercredi',
        },
  scoreA: score,
  scoreB: score == null ? null : score + 1,
  winsA: 123,
  winsB: 23,
  unassignedGoalsA: 2,
  unassignedGoalsC: tournament ? 1 : 0,
);
List<SessionParticipantDetail> roster() => [
  for (final team in Team.values)
    for (final n in [0, 1, 2, 3])
      SessionParticipantDetail(
        participation: Participation(
          id: '${team.name}$n',
          sessionId: 'result',
          playerId: '${team.name}$n',
          team: team,
          goals: n,
        ),
        playerName: n == 1
            ? 'Jean-Baptiste de La Fontaine'
            : 'Joueur ${team.name} $n',
      ),
  const SessionParticipantDetail(
    participation: Participation(
      id: 'foreign',
      sessionId: 'other',
      playerId: 'other',
      team: Team.a,
      goals: 99,
    ),
    playerName: 'AUTRE SÉANCE',
  ),
];

// Check readability, rather than accepting a paragraph which wraps every few
// letters without reporting a RenderFlex overflow.
void expectWholeWords(WidgetTester tester, Finder finder, double available) {
  for (final element in finder.evaluate()) {
    final paragraph = element.findRenderObject()! as RenderParagraph;
    var required = 0.0;
    for (final word in paragraph.text.toPlainText().split(RegExp(r'\s+'))) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: paragraph.text.style),
        textDirection: paragraph.textDirection,
        textScaler: paragraph.textScaler,
      )..layout();
      required = math.max(required, painter.width);
      painter.dispose();
    }
    expect(
      paragraph.size.width + 0.1,
      greaterThanOrEqualTo(math.min(required, available)),
      reason: 'HR01/02 mot entier : ${paragraph.text.toPlainText()}',
    );
  }
}

void main() {
  setUpAll(initializeV2Fonts);
  Future<void> mount(
    WidgetTester tester,
    Session s, {
    double width = 320,
    double scale = 2,
    bool dark = false,
    bool fullHome = false,
    String state = 'data',
    GoRouter? router,
  }) async {
    tester.view.physicalSize = Size(width, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Widget media(BuildContext context, Widget? child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    );
    final summary = SessionSummaryItem(session: s, playerCount: 123);
    final child = router == null
        ? MaterialApp(
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            builder: media,
            home: fullHome
                ? const HomeScreen()
                : Scaffold(
                    body: SingleChildScrollView(
                      padding: const EdgeInsets.all(34),
                      child: HomeSessionResult(session: s),
                    ),
                  ),
          )
        : MaterialApp.router(
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            builder: media,
            routerConfig: router,
          );
    final pending = Completer<List<SessionParticipantDetail>>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          playersListProvider.overrideWith(V2Players.new),
          teamInfoProvider.overrideWith(V2Team.new),
          standingsProvider.overrideWith((ref) async => []),
          groupTotalsProvider.overrideWith((ref) async => totals),
          activeDraftSessionProvider.overrideWith(
            (ref) async => s.status == SessionStatus.draft ? s : null,
          ),
          allSessionsProvider.overrideWith(
            (ref) async => state == 'no-session' ? [] : [summary],
          ),
          sessionParticipantsProvider('result').overrideWith(
            (ref) => switch (state) {
              'loading' => pending.future,
              'error' => Future.error(StateError('QA indisponible')),
              'empty' => Future.value([]),
              _ => Future.value(roster()),
            },
          ),
        ],
        child: child,
      ),
    );
    if (state == 'loading') {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    } else {
      await tester.pumpAndSettle();
    }
  }

  {
    for (final width in [320.0, 393.0, 1440.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final dark in [false, true]) {
          for (final tournament in [false, true]) {
            testWidgets(
              'HR01-05 Home $width/$scale/$dark/tournament=$tournament',
              (tester) async {
                final s = game(tournament: tournament);
                await mount(
                  tester,
                  s,
                  width: width,
                  scale: scale,
                  dark: dark,
                  fullHome: true,
                );
                expect(tester.takeException(), isNull);
                final date = SessionSummaryItem(
                  session: s,
                  playerCount: 123,
                ).formattedDateTime;
                expectWholeWords(tester, find.text(date), width - 68);
                if (width == 393 && scale == 1 && !tournament) {
                  expect(
                    (tester.getCenter(find.text(s.teamName(Team.a))).dy -
                            tester.getCenter(find.text(s.teamName(Team.b))).dy)
                        .abs(),
                    lessThan(1),
                    reason: 'HR08 identités côte à côte à taille normale',
                  );
                }
                expect(find.text('Clôturée'), findsOneWidget);
                expect(find.text('123 j.'), findsOneWidget);
                if (width / scale < 400) {
                  expectWholeWords(
                    tester,
                    find.text(s.teamName(Team.a)),
                    width - 68,
                  );
                  expectWholeWords(
                    tester,
                    find.text(s.teamName(Team.b)),
                    width - 68,
                  );
                  if (tournament) {
                    expectWholeWords(
                      tester,
                      find.text(s.teamName(Team.c)),
                      width - 68,
                    );
                  }
                }
                expect(
                  find.descendant(
                    of: find.byType(HomeSessionResult),
                    matching: find.byType(FittedBox),
                  ),
                  findsNothing,
                  reason: 'HR02 aucun score réduit',
                );
                expect(find.text('AUTRE SÉANCE'), findsNothing);
                await tester.pumpWidget(const SizedBox.shrink());
                await tester.pump();
              },
            );
          }
        }
      }
    }
  }
  for (final tournament in [false, true]) {
    for (final score in <int?>[null, 0, 12, 1234]) {
      for (final state in ['data', 'empty', 'loading', 'error']) {
        testWidgets(
          'HR03/06 score=$score tournament=$tournament participants=$state',
          (tester) async {
            await mount(
              tester,
              game(tournament: tournament, score: score, emptyNames: true),
              state: state,
            );
            expect(tester.takeException(), isNull);
            expect(find.byType(FittedBox), findsNothing);
            if (state == 'loading') {
              expect(find.text('Chargement des buteurs…'), findsOneWidget);
            }
            if (state == 'error') {
              expect(find.text('Buteurs indisponibles'), findsOneWidget);
            }
            if (!tournament) expect(find.text('${score ?? 0}'), findsWidgets);
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump();
          },
        );
      }
    }
  }
  for (final tournament in [false, true]) {
    for (final active in [false, true]) {
      testWidgets(
        'HR07/09 ouvre exactement résultat tournoi=$tournament actif=$active',
        (tester) async {
          final router = GoRouter(
            routes: [
              GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
              GoRoute(
                path: '/seances/:id',
                builder: (_, state) => Scaffold(
                  body: Text('Détail ${state.pathParameters['id']}'),
                ),
              ),
            ],
          );
          addTearDown(router.dispose);
          await mount(
            tester,
            game(tournament: tournament, active: active),
            fullHome: true,
            router: router,
          );
          final target = active
              ? find.text('Reprendre le match en direct')
              : find.text(
                  SessionSummaryItem(
                    session: game(tournament: tournament),
                    playerCount: 123,
                  ).formattedDateTime,
                );
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
          expect(find.text('Détail result'), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  testWidgets('HR07 accueil sans historique garde son état vide', (
    tester,
  ) async {
    await mount(tester, game(), fullHome: true, state: 'no-session');
    expect(find.text('Aucune séance pour le moment'), findsOneWidget);
    expect(find.byType(HomeSessionResult), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('HR08 largeur, grand texte et réponse ancienne restent isolés', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var session = game();
    var scale = 1.0;
    late StateSetter redraw;
    final previous = Completer<List<SessionParticipantDetail>>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionParticipantsProvider.overrideWith(
            (ref, id) => id == 'result'
                ? previous.future
                : Future.value([
                    const SessionParticipantDetail(
                      participation: Participation(
                        id: 'fresh-player',
                        sessionId: 'fresh',
                        playerId: 'fresh-player',
                        team: Team.a,
                        goals: 1,
                      ),
                      playerName: 'Nouveau buteur',
                    ),
                  ]),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: StatefulBuilder(
            builder: (context, setState) {
              redraw = setState;
              return MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: Scaffold(
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.all(34),
                    child: HomeSessionResult(session: session),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Chargement des buteurs…'), findsOneWidget);
    tester.view.physicalSize = const Size(320, 852);
    redraw(() {
      session = session.copyWith(id: 'fresh', scoreA: 7);
      scale = 2;
    });
    await tester.pumpAndSettle();
    expect(find.text('Nouveau buteur'), findsOneWidget);
    expect(find.text('7'), findsOneWidget);
    previous.complete(roster());
    await tester.pumpAndSettle();
    expect(find.text('Jean-Baptiste de La Fontaine'), findsNothing);
    expect(find.text('Nouveau buteur'), findsOneWidget);
    expectWholeWords(tester, find.text(session.teamName(Team.a)), 252);
    expect(tester.takeException(), isNull);
  });
}
