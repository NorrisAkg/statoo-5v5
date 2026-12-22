import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:statoo/core/widgets/primary_button.dart';
import 'package:statoo/features/sessions/domain/participation.dart';
import 'package:statoo/features/sessions/presentation/goal_attribution_sheet.dart';
import 'package:statoo/features/team/application/team_provider.dart';

import '../../support/attribution_test_harness.dart';
import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart';

void main() {
  setUpAll(initializeV2Fonts);
  for (final board in [false, true]) {
    for (final part in [
      'service',
      'identity',
      'account',
      'token',
      'url',
      'remote-group',
      'group',
      'session',
      'permission',
      'scorer',
      'assist',
    ]) {
      testWidgets('AT06 picker context $part board=$board', (t) async {
        final h = AttributionHarness(
          board: board,
          team: board ? Team.c : Team.a,
        );
        await h.mount(t);
        await h.open(t);
        await attributionTap(t, find.byKey(const ValueKey('scorer_tile_long')));
        if (part == 'group') {
          (h.container.read(activeTeamIdProvider.notifier) as AttributionGroup)
              .change();
        } else if (part == 'session') {
          h.session = h.session.copyWith(id: 'other');
          h.refresh();
        } else if (part == 'permission') {
          h
            ..editable = false
            ..refresh();
        } else if (part == 'scorer' || part == 'assist') {
          h.roster = h.roster
              .where(
                (p) =>
                    p.participation.id != (part == 'scorer' ? 'long' : 'Boris'),
              )
              .toList();
          h.refresh();
        } else {
          h.changeConnection(part);
        }
        await t.pump();
        await attributionTap(
          t,
          find.byKey(const ValueKey('assist_tile_Boris')),
        );
        expect(h.recorder.actions, isEmpty);
        expect(t.takeException(), isNull);
      });
    }
  }
  for (final board in [false, true]) {
    for (final outcome in ['success', 'error']) {
      for (final context in ['account', 'token', 'group', 'page']) {
        testWidgets('AT06 late $outcome after $context change board=$board', (
          t,
        ) async {
          final h = AttributionHarness(
            board: board,
            team: board ? Team.c : Team.a,
          );
          await h.mount(t);
          await h.open(t);
          await attributionTap(
            t,
            find.byKey(const ValueKey('scorer_tile_long')),
          );
          h.recorder.gate = Completer<void>();
          h.recorder.fail = outcome == 'error';
          await attributionTap(
            t,
            find.text('But solo (sans passeur)'),
            settle: false,
          );
          await t.pump(const Duration(milliseconds: 400));
          expect(h.recorder.actions, hasLength(1));
          if (context == 'group') {
            (h.container.read(
              activeTeamIdProvider.notifier,
            ) as AttributionGroup).change();
          } else if (context == 'page') {
            // Keep navigation explicit across the pinned and installed SDK annotations.
            // ignore: unnecessary_unawaited
            unawaited(
              Navigator.of(t.element(find.byType(Scaffold).first)).push(
                MaterialPageRoute<void>(
                  builder: (_) => const Scaffold(body: Text('Autre page')),
                ),
              ),
            );
            await t.pumpAndSettle();
          } else {
            h.changeConnection(context);
          }
          h.recorder.gate!.complete();
          await t.pumpAndSettle();
          expect(find.text('Enregistré sur cet appareil'), findsNothing);
          expect(find.textContaining('PRIVATE_'), findsNothing);
          expect(
            find.text('Enregistrement impossible. Réessayez.'),
            findsNothing,
          );
        });
      }
    }
  }
  for (final board in [false, true]) {
    testWidgets('AT05 read only board=$board', (t) async {
      final h = AttributionHarness(board: board)..editable = false;
      await h.mount(t);
      if (board) {
        expect(find.byKey(const ValueKey('tournament_goal_a')), findsNothing);
      } else {
        expect(find.byKey(const ValueKey('terrain-goal-a')), findsNothing);
      }
      expect(h.recorder.actions, isEmpty);
    });
  }
  testWidgets('AT05 correction has current context and unchanged edit target', (
    t,
  ) async {
    final h = AttributionHarness(terrain: false);
    await h.mount(t);
    await attributionTap(t, find.text('Modifier ce but'));
    expect(find.byKey(const ValueKey('attribution-context')), findsOneWidget);
    expect(
      find.text('Modifier le but · le score reste inchangé'),
      findsOneWidget,
    );
    await captureSport(t, 'attribution-correction');
    await attributionTap(t, find.text('Changer de buteur'));
    await attributionTap(t, find.byKey(const ValueKey('scorer_tile_Boris')));
    await attributionTap(t, find.byKey(const ValueKey('assist_tile_long')));
    expect(h.recorder.edits, ['old']);
    expect(h.recorder.actions.single?['player'], 'Boris');
    expect(h.recorder.actions.single?['assist'], 'long');
    expect(h.session.scoreA, 12);
  });
  testWidgets('AT05 pending single write and recoverable error', (t) async {
    final h = AttributionHarness();
    await h.mount(t);
    await h.open(t);
    await attributionTap(t, find.byKey(const ValueKey('scorer_tile_long')));
    h.recorder.gate = Completer<void>();
    h.recorder.fail = true;
    final callback = t
        .widget<PrimaryButton>(
          find.descendant(
            of: find.byType(GoalAttributionSheet),
            matching: find.byType(PrimaryButton),
          ),
        )
        .onPressed!;
    callback();
    callback();
    await t.pump(const Duration(milliseconds: 400));
    expect(h.recorder.actions, hasLength(1));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.byType(GoalAttributionSheet), findsNothing);
    await attributionReveal(
      t,
      find.text('Enregistrement en cours…'),
      settle: false,
    );
    expect(find.text('Enregistrement en cours…').hitTestable(), findsOneWidget);
    await captureSport(t, 'attribution-pending');
    h.recorder.gate!.complete();
    await t.pumpAndSettle();
    expect(find.text('Enregistrement impossible. Réessayez.'), findsOneWidget);
    expect(find.textContaining('PRIVATE_'), findsNothing);
    await captureSport(t, 'attribution-error');
    h.recorder.fail = false;
    h.recorder.gate = null;
    await h.open(t);
    await attributionTap(t, find.byKey(const ValueKey('scorer_tile_long')));
    await attributionTap(t, find.text('But solo (sans passeur)'));
    expect(h.recorder.actions, hasLength(2));
    expect(find.text('Enregistré sur cet appareil'), findsOneWidget);
  });
  testWidgets('AT03 covered sheet ignores captured completion callback', (
    t,
  ) async {
    final h = AttributionHarness(direct: true);
    await h.mount(t);
    await h.open(t);
    await attributionTap(t, find.byKey(const ValueKey('scorer_tile_long')));
    final callback = t
        .widget<PrimaryButton>(
          find.descendant(
            of: find.byType(GoalAttributionSheet),
            matching: find.byType(PrimaryButton),
          ),
        )
        .onPressed!;
    final navigator = Navigator.of(
      t.element(find.byType(GoalAttributionSheet)),
    );
    // Keep navigation explicit across the pinned and installed SDK annotations.
    // ignore: unnecessary_unawaited
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Autre page')),
        ),
      ),
    );
    await t.pumpAndSettle();
    callback();
    await t.pumpAndSettle();
    expect(find.text('Autre page'), findsOneWidget);
    expect(h.completed, 0);
    expect(h.result, isNull);
  });
}
