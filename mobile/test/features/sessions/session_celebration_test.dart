import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/sessions/domain/participation.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';
import 'package:statoo/features/sessions/presentation/session_celebration.dart';

import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart';

void main() {
  setUpAll(initializeV2Fonts);
  final s = Session(
    id: 's',
    playedAt: DateTime(2026),
    scoreA: 2,
    scoreB: 0,
    teamNames: const {'A': 'Atlas', 'B': 'Union', 'C': 'Sporting'},
  );
  test('REF-07 correct winner and all tie variants', () {
    expect(sessionCelebrationMessage(s), contains('Atlas'));
    expect(sessionCelebrationMessage(s.copyWith(scoreB: 3)), contains('Union'));
    expect(
      sessionCelebrationMessage(s.copyWith(scoreB: 2)),
      contains('Bravo à tous'),
    );
    final t = s.copyWith(
      sessionType: SessionType.tournament3,
      winsA: 1,
      winsB: 2,
      winsC: 3,
    );
    expect(sessionCelebrationMessage(t), contains('Sporting'));
    expect(
      sessionCelebrationMessage(t.copyWith(winsA: 3)),
      allOf(contains('Atlas'), contains('Sporting')),
    );
    expect(
      sessionCelebrationMessage(t.copyWith(winsA: 3, winsB: 3)),
      contains('Bravo à tous'),
    );
  });
  for (final reduced in [false, true]) {
    testWidgets('REF-09 animation reduced=$reduced', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: SessionCelebration(session: s),
          ),
        ),
      );
      expect(find.textContaining('Atlas'), findsWidgets);
      expect(
        find.byKey(const ValueKey('celebration-confetti')),
        reduced ? findsNothing : findsOneWidget,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final dark in [false, true]) {
        testWidgets('REF-10 celebration $width $scale dark=$dark', (
          tester,
        ) async {
          tester.view.physicalSize = Size(width, 700);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            RepaintBoundary(
              key: const ValueKey('sport_capture'),
              child: MaterialApp(
                theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
                home: MediaQuery(
                  data: MediaQueryData(size: Size(width,700), textScaler: TextScaler.linear(scale)),
                  child: SessionCelebration(
                    continueLabel: 'Continuer · Point financier',
                    onShareSummary: () {},
                    participants: const [
                      SessionParticipantDetail(
                        participation: Participation(
                          id: 'qa',
                          sessionId: 's',
                          playerId: 'qa',
                          team: Team.a,
                          goals: 2,
                        ),
                        playerName: 'Jean-Baptiste de La Fontaine',
                      ),
                    ],
                    session: s.copyWith(
                      teamNames: const {
                        'A':
                            'Association sportive au nom particulièrement long',
                      },
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text('Continuer · Point financier'), findsOneWidget);
          for (final element in find.textContaining('Association').evaluate()) {
            final paragraph = element.renderObject! as RenderParagraph;
            final text = (element.widget as Text).data!;
            for (final word in ['Association', 'particulièrement']) {
              final offset = text.indexOf(word);
              expect(
                paragraph.getBoxesForSelection(
                  TextSelection(
                    baseOffset: offset,
                    extentOffset: offset + word.length,
                  ),
                ),
                hasLength(1),
                reason: 'Le nom du groupe reste lisible, mot entier : $word',
              );
            }
          }
          await captureSport(tester, 'cloture-$width-$scale-$dark');
        });
      }
    }
  }
  for (final tournament in [false, true]) {
    testWidgets(
      'SP10 final summary includes score, scorers and unassigned goals tournament=$tournament',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: SessionCelebration(
              session: s.copyWith(
                status: SessionStatus.closed,
                sessionType: tournament
                    ? SessionType.tournament3
                    : SessionType.classic2,
                winsA: 3,
                winsB: 2,
                winsC: 1,
                unassignedGoalsA: 1,
              ),
              participants: const [
                SessionParticipantDetail(
                  participation: Participation(
                    id: 'p',
                    sessionId: 's',
                    playerId: 'p',
                    team: Team.a,
                    goals: 1,
                    assists: 1,
                  ),
                  playerName: 'Alexandre du Grand Quartier',
                ),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text(tournament ? 'Atlas · Victoires' : 'Atlas · Buts'),
          findsOneWidget,
        );
        expect(
          find.textContaining('Alexandre du Grand Quartier · 1 but'),
          findsOneWidget,
        );
        expect(find.text('1 but(s) non attribué(s)'), findsOneWidget);
        expect(
          find.text(
            tournament ? 'Sporting · Victoires' : 'Sporting · Buts',
          ),
          tournament ? findsOneWidget : findsNothing,
        );
      },
    );
  }
  testWidgets('SP05 final summary and MVP exclude another session', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: SessionCelebration(
          session: s,
          participants: const [
            SessionParticipantDetail(
              participation: Participation(
                id: 'real',
                sessionId: 's',
                playerId: 'real',
                team: Team.a,
                goals: 1,
              ),
              playerName: 'Real player',
            ),
            SessionParticipantDetail(
              participation: Participation(
                id: 'foreign',
                sessionId: 'other',
                playerId: 'foreign',
                team: Team.a,
                goals: 1000,
              ),
              playerName: 'Foreign player',
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Foreign player'), findsNothing);
    expect(find.textContaining('Real player'), findsWidgets);
  });
}
