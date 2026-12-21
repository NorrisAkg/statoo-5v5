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

final session = Session(
  id: 'final',
  playedAt: DateTime(2026, 12, 15),
  status: SessionStatus.closed,
  scoreA: 5,
  scoreB: 3,
  teamNames: const {
    'A': 'Association sportive des Collines',
    'B': 'Étoile du Nord',
    'C': 'Sporting',
  },
);
SessionParticipantDetail player(
  String id, {
  String? source,
  Team team = Team.a,
  int goals = 2,
}) => SessionParticipantDetail(
  participation: Participation(
    id: id,
    sessionId: source ?? 'final',
    playerId: id,
    team: team,
    goals: goals,
    assists: 1,
  ),
  playerName: id,
);
Future<void> mount(
  WidgetTester t,
  Session s, {
  double width = 393,
  double scale = 1,
  bool dark = false,
  List<SessionParticipantDetail> players = const [],
  VoidCallback? share,
  VoidCallback? next,
  String label = 'Continuer',
}) async {
  t.view.physicalSize = Size(width, 850);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('sport_capture'),
      child: MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(width, 850),
            textScaler: TextScaler.linear(scale),
          ),
          child: SessionCelebration(
            session: s,
            participants: players,
            onShareSummary: share,
            onContinue: next,
            continueLabel: label,
            effectsEnabled: false,
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void main() {
  setUpAll(initializeV2Fonts);
  for (final tournament in [false, true]) {
    for (final width in [320.0, 393.0, 1280.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final dark in [false, true]) {
          testWidgets(
            'CF01 layout tournament=$tournament width=$width scale=$scale dark=$dark',
            (t) async {
              await mount(
                t,
                session.copyWith(
                  sessionType: tournament
                      ? SessionType.tournament3
                      : SessionType.classic2,
                  winsA: 3,
                  winsB: 2,
                  winsC: 1,
                  unassignedGoalsA: 1,
                ),
                width: width,
                scale: scale,
                dark: dark,
                players: [player('Jean-Baptiste de La Fontaine')],
                share: () {},
                next: () {},
                label: 'Continuer · Point financier',
              );
              expect(find.text('Coup de sifflet final'), findsOneWidget);
              expect(find.text('Résultat final'), findsOneWidget);
              expect(
                find.text(
                  tournament
                      ? 'Tournoi · 3 équipes · Amical'
                      : 'Match · 2 équipes · Amical',
                ),
                findsOneWidget,
              );
              expect(
                find.text(
                  tournament ? 'Sporting · Victoires' : 'Sporting · Buts',
                ),
                tournament ? findsOneWidget : findsNothing,
              );
              expect(find.text('1 but(s) non attribué(s)'), findsOneWidget);
              expect(t.takeException(), isNull);
              for (final e
                  in find.textContaining('Association sportive').evaluate()) {
                final text = (e.widget as Text).data!;
                final p = t.renderObject<RenderParagraph>(
                  find.descendant(
                    of: find.byWidget(e.widget),
                    matching: find.byType(RichText),
                  ),
                );
                for (final word in ['Association', 'sportive']) {
                  final start = text.indexOf(word);
                  expect(
                    p.getBoxesForSelection(
                      TextSelection(
                        baseOffset: start,
                        extentOffset: start + word.length,
                      ),
                    ),
                    hasLength(1),
                  );
                }
              }
              final actions = find.byKey(const ValueKey('celebration-actions'));
              expect(actions, findsOneWidget);
              for (final label in [
                'Partager le résumé',
                'Continuer · Point financier',
                'Fermer le résumé',
              ]) {
                final f = find.text(label);
                await t.ensureVisible(f);
                await t.pumpAndSettle();
                final button = find
                    .ancestor(
                      of: f,
                      matching: find.byWidgetPredicate(
                        (w) => w is ButtonStyleButton,
                      ),
                    )
                    .first;
                expect(t.getSize(button).height, greaterThanOrEqualTo(48));
              }
              await captureSport(
                t,
                'final-$tournament-$width-$scale-$dark-actions',
              );
              await t.ensureVisible(find.text('Homme du match'));
              await t.pumpAndSettle();
              expect(find.text('Homme du match').hitTestable(), findsOneWidget);
              await t.ensureVisible(find.text('Jean-Baptiste de La Fontaine'));
              await t.pumpAndSettle();
              expect(
                find.text('Jean-Baptiste de La Fontaine').hitTestable(),
                findsOneWidget,
              );
              await captureSport(
                t,
                'final-$tournament-$width-$scale-$dark-mvp',
              );
              await t.ensureVisible(find.text('Résultat final'));
              await t.pumpAndSettle();
              await captureSport(
                t,
                'final-$tournament-$width-$scale-$dark-result',
              );
              expect(t.takeException(), isNull);
            },
          );
        }
      }
    }
  }
  testWidgets('CF09 scores prominent without repeated values', (t) async {
    await mount(t, session);
    expect(
      find.text('Association sportive des Collines · Buts'),
      findsOneWidget,
    );
    expect(find.text('Étoile du Nord · Buts'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.textContaining('Collines · 5'), findsNothing);
  });
  testWidgets('CF02 empty MVP explicit, optional sharing absent, ranked type', (
    t,
  ) async {
    await mount(t, session.copyWith(isRanked: true));
    expect(find.text('Match · 2 équipes · Classé'), findsOneWidget);
    expect(
      find.text('MVP indisponible · aucune participation'),
      findsOneWidget,
    );
    expect(find.text('Partager le résumé'), findsNothing);
  });
  testWidgets('CF03 co MVP and source session isolation', (t) async {
    await mount(
      t,
      session,
      players: [
        player('Alex'),
        player('Sam'),
        player('Intrus', source: 'other', goals: 999),
      ],
    );
    expect(find.text('Hommes du match'), findsOneWidget);
    expect(find.text('Alex'), findsOneWidget);
    expect(find.text('Sam'), findsOneWidget);
    expect(find.textContaining('Intrus'), findsNothing);
  });
  for (final absentA in [false, true]) {
    testWidgets('CF04 absent score is unknown absentA=$absentA', (t) async {
      final s = session.copyWith(
        scoreA: absentA ? null : 5,
        scoreB: absentA ? 3 : null,
      );
      expect(sessionCelebrationMessage(s), 'Résultat indisponible');
      await mount(t, s);
      expect(find.text('—'), findsOneWidget);
      expect(find.text('Résultat indisponible'), findsOneWidget);
    });
  }
  for (final first in ['share', 'next']) {
    testWidgets('CF05 one decision even when callback does not pop: $first', (
      t,
    ) async {
      var shares = 0;
      var next = 0;
      await mount(t, session, share: () => shares++, next: () => next++);
      final share = t.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Partager le résumé'),
      );
      final go = t.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Continuer'),
      );
      if (first == 'share') {
        share.onPressed!();
        share.onPressed!();
        go.onPressed!();
      } else {
        go.onPressed!();
        go.onPressed!();
        share.onPressed!();
      }
      expect(shares, first == 'share' ? 1 : 0);
      expect(next, first == 'next' ? 1 : 0);
    });
  }
  for (final action in ['Partager le résumé', 'Continuer']) {
    testWidgets('CF06 covered route ignores captured $action callback', (
      t,
    ) async {
      var calls = 0;
      await mount(t, session, share: () => calls++, next: () => calls++);
      final callback = t
          .widget<ButtonStyleButton>(
            find
                .ancestor(
                  of: find.text(action),
                  matching: find.byWidgetPredicate(
                    (w) => w is ButtonStyleButton,
                  ),
                )
                .first,
          )
          .onPressed!;
      final ctx = t.element(find.byType(SessionCelebration));
      Navigator.of(ctx).push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Couverture')),
        ),
      );
      await t.pumpAndSettle();
      callback();
      expect(calls, 0);
    });
  }
  for (final barrier in [false, true]) {
    testWidgets(
      'CF07 explicit close or barrier does not continue/share barrier=$barrier',
      (t) async {
        var calls = 0;
        await t.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showDialog<void>(
                    context: context,
                    builder: (_) => SessionCelebration(
                      session: session,
                      effectsEnabled: false,
                      onContinue: () => calls++,
                      onShareSummary: () => calls++,
                    ),
                  ),
                  child: const Text('Ouvrir'),
                ),
              ),
            ),
          ),
        );
        await t.tap(find.text('Ouvrir'));
        await t.pumpAndSettle();
        if (barrier) {
          await t.tapAt(const Offset(5, 5));
        } else {
          await t.ensureVisible(find.text('Fermer le résumé'));
          await t.tap(find.text('Fermer le résumé'));
        }
        await t.pumpAndSettle();
        expect(find.byType(SessionCelebration), findsNothing);
        expect(calls, 0);
      },
    );
  }
  testWidgets('CF08 default continuation pops summary', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) =>
                    SessionCelebration(session: session, effectsEnabled: false),
              ),
              child: const Text('Ouvrir'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Ouvrir'));
    await t.pumpAndSettle();
    await t.tap(find.text('Continuer'));
    await t.pumpAndSettle();
    expect(find.byType(SessionCelebration), findsNothing);
  });
}
