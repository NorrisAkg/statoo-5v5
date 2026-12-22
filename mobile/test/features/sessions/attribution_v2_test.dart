import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:remixicon/remixicon.dart';
import 'package:statoo/core/widgets/primary_button.dart';
import 'package:statoo/features/sessions/domain/participation.dart';
import 'package:statoo/features/sessions/presentation/goal_attribution_sheet.dart';

import '../../support/attribution_test_harness.dart';
import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart';

Finder tile(String id, {bool assist = false}) =>
    find.byKey(ValueKey('${assist ? 'assist' : 'scorer'}_tile_$id'));
void expectWholeWord(WidgetTester t, Finder f, String value) {
  final paragraph = t.renderObject<RenderParagraph>(
    find.descendant(
      of: find.descendant(of: find.byType(GoalAttributionSheet), matching: f),
      matching: find.byType(RichText),
    ),
  );
  final text = paragraph.text.toPlainText();
  final start = text.indexOf(value);
  expect(start, greaterThanOrEqualTo(0));
  expect(
    paragraph.getBoxesForSelection(
      TextSelection(baseOffset: start, extentOffset: start + value.length),
    ),
    hasLength(1),
  );
}

void main() {
  setUpAll(initializeV2Fonts);
  for (final tour in [false, true]) {
    for (final width in [320.0, 393.0, 1280.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final dark in [false, true]) {
          testWidgets(
            'AT01 two steps tour=$tour width=$width scale=$scale dark=$dark',
            (t) async {
              final h = AttributionHarness(team: tour ? Team.c : Team.a);
              await h.mount(t, width: width, scale: scale, dark: dark);
              await h.open(t);
              final context = find.byKey(const ValueKey('attribution-context'));
              expect(context, findsOneWidget);
              expect(
                find.text(tour ? 'Victoires actuelles' : 'Score actuel'),
                findsOneWidget,
              );
              expect(
                find.byKey(const ValueKey('attribution-value-a')),
                findsOneWidget,
              );
              expect(
                t
                    .widget<Text>(
                      find.byKey(const ValueKey('attribution-value-a')),
                    )
                    .data,
                tour ? '3' : '12',
              );
              expect(
                t
                    .widget<Text>(
                      find.byKey(const ValueKey('attribution-value-b')),
                    )
                    .data,
                tour ? '2' : '9',
              );
              if (tour) {
                expect(
                  t
                      .widget<Text>(
                        find.byKey(const ValueKey('attribution-value-c')),
                      )
                      .data,
                  '1',
                );
                expect(
                  find.text('Un but ne modifie pas les victoires.'),
                  findsOneWidget,
                );
              }
              expect(tile('Foreign'), findsNothing);
              expect(tile('Other team'), findsNothing);
              await attributionReveal(t, context);
              await captureSport(
                t,
                'attribution-$tour-$width-$scale-$dark-scorer-context',
              );
              await attributionReveal(t, tile('long'));
              expectWholeWord(
                t,
                find.text(attributionLongName),
                'particulièrement',
              );
              for (final id in ['long', 'Boris', 'Chloé', 'Dina', 'Émile']) {
                expect(t.getSize(tile(id)).height, greaterThanOrEqualTo(48));
              }
              final first = t.getRect(tile('long'));
              final second = t.getRect(tile('Boris'));
              final last = t.getRect(tile('Émile'));
              if (width >= 393 && scale == 1) {
                expect(first.width, closeTo(second.width, 1));
                expect(first.top, closeTo(second.top, 1));
                expect(last.width, greaterThan(first.width));
              } else {
                expect(first.left, closeTo(second.left, 1));
                expect(second.top, greaterThan(first.top));
              }
              await captureSport(
                t,
                'attribution-$tour-$width-$scale-$dark-scorer-choices',
              );
              await attributionReveal(t, find.text('Annuler'));
              expect(find.text('Annuler').hitTestable(), findsOneWidget);
              await captureSport(
                t,
                'attribution-$tour-$width-$scale-$dark-scorer-actions',
              );
              await attributionTap(t, tile('long'));
              expect(h.recorder.actions, isEmpty);
              expect(tile('long', assist: true), findsNothing);
              expect(find.text('Changer de buteur'), findsOneWidget);
              expect(find.text('2. Passeur'), findsOneWidget);
              await attributionReveal(
                t,
                find.text('But de $attributionLongName !'),
              );
              expectWholeWord(
                t,
                find.text('But de $attributionLongName !'),
                'particulièrement',
              );
              await captureSport(
                t,
                'attribution-$tour-$width-$scale-$dark-assist-context',
              );
              await attributionReveal(t, tile('Boris', assist: true));
              await captureSport(
                t,
                'attribution-$tour-$width-$scale-$dark-assist-choices',
              );
              await attributionReveal(t, find.text('But solo (sans passeur)'));
              expect(
                find.text('But solo (sans passeur)').hitTestable(),
                findsOneWidget,
              );
              await captureSport(
                t,
                'attribution-$tour-$width-$scale-$dark-assist-actions',
              );
              expect(t.takeException(), isNull);
              expect(
                t.getSize(find.byType(GoalAttributionSheet)).width,
                lessThanOrEqualTo(640),
              );
            },
          );
        }
      }
    }
  }
  for (final key in ['goal_csc_button', 'goal_unattributed_button']) {
    for (final team in Team.values) {
      testWidgets('AT04 special $key team=$team', (t) async {
        final h = AttributionHarness(team: team);
        await h.mount(t);
        await h.open(t);
        await attributionTap(t, find.byKey(ValueKey(key)));
        expect(h.recorder.actions.single, {
          'type': 'goal',
          'team': team.name.toUpperCase(),
          'player': null,
          'assist': null,
          'delta': 1,
          if (key == 'goal_csc_button') 'ownGoal': true,
        });
      });
    }
  }
  for (final mode in ['assist', 'solo', 'change']) {
    testWidgets('AT02/03 $mode payload and transition', (t) async {
      final h = AttributionHarness();
      await h.mount(t);
      await h.open(t);
      await attributionTap(t, tile('long'));
      if (mode == 'change') {
        await attributionTap(t, find.text('Changer de buteur'));
        expect(h.recorder.actions, isEmpty);
        await attributionTap(t, tile('Boris'));
      }
      await attributionTap(
        t,
        mode == 'assist'
            ? tile('Boris', assist: true)
            : find.text('But solo (sans passeur)'),
      );
      expect(h.recorder.actions, hasLength(1));
      expect(
        h.recorder.actions.single?['player'],
        mode == 'change' ? 'Boris' : 'long',
      );
      expect(
        h.recorder.actions.single?['assist'],
        mode == 'assist' ? 'Boris' : null,
      );
    });
  }
  for (final step in [1, 2]) {
    for (final how in ['cancel', 'back', 'barrier']) {
      testWidgets('AT03 $how discards step $step', (t) async {
        final h = AttributionHarness(direct: true);
        await h.mount(t);
        await h.open(t);
        if (step == 2) {
          await attributionTap(t, tile('long'));
        }
        if (how == 'cancel') {
          await attributionTap(t, find.text('Annuler'));
        } else if (how == 'back') {
          await t.binding.handlePopRoute();
          await t.pumpAndSettle();
        } else {
          await t.tapAt(const Offset(3, 3));
          await t.pumpAndSettle();
        }
        expect(h.result, isNull);
        expect(h.completed, 1);
        expect(find.text('Ouvrir'), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  }
  testWidgets('AT03 native keyboard and semantic choices', (t) async {
    final h = AttributionHarness(direct: true);
    await h.mount(t);
    await h.open(t);
    await attributionReveal(t, tile('long'));
    final node = t.getSemantics(tile('long'));
    expect(
      node.getSemanticsData().label,
      contains('Choisir $attributionLongName comme buteur'),
    );
    expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
    final button = find.descendant(
      of: tile('long'),
      matching: find.byType(OutlinedButton),
    );
    expect(button, findsOneWidget);
    Focus.of(
      t.element(find.descendant(of: button, matching: find.byType(Text)).first),
    ).requestFocus();
    await t.pump();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(find.text('But de $attributionLongName !'), findsOneWidget);
  });
  testWidgets(
    'AT07 completed step uses bundled icon instead of missing glyph',
    (t) async {
      final h = AttributionHarness(direct: true);
      await h.mount(t);
      await h.open(t);
      await attributionTap(t, tile('long'));
      expect(find.text('✓ 1. Buteur'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(GoalAttributionSheet),
          matching: find.byIcon(Remix.check_line),
        ),
        findsOneWidget,
      );
    },
  );
  for (final cancel in [false, true]) {
    testWidgets('AT03 first callback wins cancel=$cancel', (t) async {
      final h = AttributionHarness(direct: true);
      await h.mount(t);
      await h.open(t);
      await attributionTap(t, tile('long'));
      final solo = t
          .widget<PrimaryButton>(find.byType(PrimaryButton))
          .onPressed!;
      final cancelAction = t
          .widget<TextButton>(find.widgetWithText(TextButton, 'Annuler'))
          .onPressed!;
      if (cancel) {
        cancelAction();
        solo();
        cancelAction();
      } else {
        solo();
        solo();
        cancelAction();
      }
      await t.pumpAndSettle();
      expect(h.completed, 1);
      expect(h.result, cancel ? isNull : isNotNull);
      expect(find.text('Ouvrir'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
  for (final phase in ['assist', 'solo', 'special']) {
    testWidgets('AT03 stale $phase callback does not validate another step', (
      t,
    ) async {
      final h = AttributionHarness(direct: true);
      await h.mount(t);
      await h.open(t);
      late VoidCallback callback;
      if (phase == 'special') {
        callback = t
            .widget<OutlinedButton>(
              find.byKey(const ValueKey('goal_csc_button')),
            )
            .onPressed!;
        await attributionTap(t, tile('long'));
      } else {
        await attributionTap(t, tile('long'));
        if (phase == 'solo') {
          callback = t
              .widget<PrimaryButton>(find.byType(PrimaryButton))
              .onPressed!;
        } else {
          final button = find.descendant(
            of: tile('Boris', assist: true),
            matching: find.byType(OutlinedButton),
          );
          expect(button, findsOneWidget);
          callback = t.widget<OutlinedButton>(button).onPressed!;
        }
        await attributionTap(t, find.text('Changer de buteur'));
        await attributionTap(t, tile('Boris'));
      }
      callback();
      await t.pumpAndSettle();
      expect(h.completed, 0);
      expect(h.result, isNull);
      expect(find.byType(GoalAttributionSheet), findsOneWidget);
    });
  }
  for (final amount in [0, 1]) {
    testWidgets('AT04 explicit roster $amount', (t) async {
      final h = AttributionHarness();
      h.roster = h.roster.take(amount).toList();
      await h.mount(t);
      await h.open(t);
      if (amount == 0) {
        expect(
          find.text('Aucun joueur disponible dans cette équipe.'),
          findsOneWidget,
        );
        await captureSport(t, 'attribution-empty');
        await attributionTap(
          t,
          find.byKey(const ValueKey('goal_unattributed_button')),
        );
      } else {
        await attributionTap(t, tile('long'));
        expect(
          find.text('Aucun coéquipier disponible pour la passe.'),
          findsOneWidget,
        );
        await captureSport(t, 'attribution-alone');
        await attributionTap(t, find.text('But solo (sans passeur)'));
      }
      expect(h.recorder.actions, hasLength(1));
    });
  }
  testWidgets('AT04 missing initial scorer is explicit', (t) async {
    final h = AttributionHarness(
      direct: true,
      editing: true,
      initialScorer: 'missing',
    );
    await h.mount(t);
    await h.open(t);
    expect(
      find.text(
        'Le buteur initial n’est plus disponible. Choisissez une nouvelle attribution.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Modifier le but · le score reste inchangé'),
      findsOneWidget,
    );
    await captureSport(t, 'attribution-invalid-scorer');
  });
  testWidgets('AT01 absent context is not a zero score', (t) async {
    final h = AttributionHarness(direct: true);
    await h.mount(t);
    await h.open(t);
    expect(find.text('Score indisponible'), findsOneWidget);
    await captureSport(t, 'attribution-no-context');
  });
  testWidgets('AT01 missing score stays unknown', (t) async {
    final h = AttributionHarness();
    h.session = h.session.copyWith(scoreA: null);
    await h.mount(t);
    await h.open(t);
    expect(
      t.widget<Text>(find.byKey(const ValueKey('attribution-value-a'))).data,
      '—',
    );
  });
  for (final width in [320.0, 393.0]) {
    testWidgets('AT02 long stats remain readable width=$width', (t) async {
      final h = AttributionHarness()
        ..roster = [
          attributionPlayer(
            'long',
            Team.a,
            name: attributionLongName,
            goals: 999999,
            assists: 888888,
          ),
        ];
      await h.mount(t, width: width, scale: 2);
      await h.open(t);
      await attributionReveal(t, tile('long'));
      expectWholeWord(t, find.text(attributionLongName), 'particulièrement');
      expect(t.takeException(), isNull);
      await captureSport(t, 'attribution-$width-long-stats');
    });
  }
  testWidgets('AT01 safe areas and keyboard leave actions reachable', (
    t,
  ) async {
    final h = AttributionHarness();
    await h.mount(t, width: 320, scale: 2, height: 568);
    await h.open(t);
    t.view.viewInsets = const FakeViewPadding(bottom: 180);
    t.view.viewPadding = const FakeViewPadding(top: 24, bottom: 34);
    await t.pumpAndSettle();
    await attributionReveal(t, find.text('Annuler'));
    expect(find.text('Annuler').hitTestable(), findsOneWidget);
    expect(t.getRect(find.text('Annuler')).bottom, lessThanOrEqualTo(388));
    expect(t.takeException(), isNull);
  });
}
