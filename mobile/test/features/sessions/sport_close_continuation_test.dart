import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/core/widgets/primary_button.dart';
import 'package:statoo/features/ranking/application/ranking_providers.dart';
import 'package:statoo/features/ranking/domain/mvp_weights.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/domain/participation.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_close_rules.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';
import 'package:statoo/features/sessions/presentation/session_celebration.dart';
import 'package:statoo/features/sessions/presentation/session_detail_screen.dart';
import 'package:statoo/features/settings/application/settings_provider.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/team/application/team_provider.dart';
import 'package:statoo/features/team/domain/team_info.dart';

class _Weights extends MvpWeightsController {
  @override
  Future<MvpWeights> build() async => MvpWeights.defaults;
}

class _Team extends TeamInfoNotifier {
  @override
  Future<TeamInfo?> build() async => null;
}

final _ref = Provider<Ref>((ref) => ref);

class _Closer extends SessionsController {
  _Closer(super._ref, this.close);
  final Future<List<CloseBlocker>> Function() close;
  @override
  Future<List<CloseBlocker>> closeSession(String id) => close();
}

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));
  for (final scenario in [
    'finance',
    'sportOnly',
    'permissionError',
    'permissionLoading',
    'failure',
    'blocker',
    'cancel',
    'dismiss',
    'stale',
    'reloadError',
    'groupChange',
    'permissionLost',
    'double',
    'routeChange',
    'effectsDisabled',
  ]) {
    testWidgets('SP10-16 closure continuation $scenario', (tester) async {
      SharedPreferences.setMockInitialValues({
        'celebration_effects': scenario != 'effectsDisabled',
      });
      final root = ProviderContainer();
      addTearDown(root.dispose);
      var current = Session(
        id: 's',
        playedAt: DateTime(2026),
        scoreA: 1,
        scoreB: 0,
        result: MatchResult.teamA,
      );
      var closed = false;
      var calls = 0;
      var financeAllowed =
          scenario != 'sportOnly' && scenario != 'effectsDisabled';
      final gate = Completer<void>();
      final controller = _Closer(root.read(_ref), () async {
        calls++;
        if (scenario == 'double' || scenario == 'routeChange') {
          await gate.future;
        }
        if (scenario == 'failure') throw StateError('Stockage indisponible');
        if (scenario == 'blocker') return [CloseBlocker.duplicatePlayer];
        closed = true;
        current = current.copyWith(
          status: SessionStatus.closed,
          scoreA: 2,
          unassignedGoalsA: 1,
        );
        return [];
      });
      final router = GoRouter(
        initialLocation: '/seances/s',
        routes: [
          GoRoute(
            path: '/other',
            builder: (_, _) => const Scaffold(body: Text('Other screen')),
          ),
          GoRoute(
            path: '/seances/s',
            builder: (_, _) => const SessionDetailScreen(sessionId: 's'),
          ),
          GoRoute(
            path: '/seances/s/finances',
            builder: (_, _) =>
                const Scaffold(body: Text('Finance destination s')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activeTeamIdProvider.overrideWith(
              () => ActiveTeamIdNotifier(initialValue: 'g'),
            ),
            activeTeamProvider.overrideWith(_Team.new),
            mvpWeightsProvider.overrideWith(_Weights.new),
            minPlayersPerSessionProvider.overrideWith(
              () => MinPlayersNotifier(initialValue: 2),
            ),
            sessionsControllerProvider.overrideWith((ref) => controller),
            liveJournalProvider('s').overrideWith((ref) async => []),
            activeSessionIdProvider.overrideWith((ref) async => 's'),
            sessionDetailProvider('s').overrideWith((ref) async {
              if (closed && scenario == 'reloadError') {
                throw StateError('Lecture impossible');
              }
              return scenario == 'stale'
                  ? current.copyWith(status: SessionStatus.draft)
                  : current;
            }),
            sessionParticipantsProvider('s').overrideWith(
              (ref) async => [
                for (final t in [Team.a, Team.b])
                  SessionParticipantDetail(
                    participation: Participation(
                      id: t.name,
                      sessionId: 's',
                      playerId: t.name,
                      team: t,
                      goals: t == Team.a ? 1 : 0,
                    ),
                    playerName: t.name,
                  ),
              ],
            ),
            canWriteSessionProvider((domain: 'sport', sessionId: 's'))
                .overrideWith((ref) async => true),
            canWriteSessionProvider((domain: 'finance', sessionId: 's'))
                .overrideWith((ref) async {
                  if (scenario == 'permissionLoading') {
                    return await Completer<bool>().future;
                  }
                  if (scenario == 'permissionError') {
                    throw StateError('Droits illisibles');
                  }
                  return financeAllowed;
                }),
          ],
          child: MaterialApp.router(
            theme: AppTheme.darkTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      final scope = ProviderScope.containerOf(
        tester.element(find.byType(SessionDetailScreen)),
      );
      final close = find.text('Clôturer la séance');
      await tester.scrollUntilVisible(
        close,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(close);
      await tester.pumpAndSettle();
      if (scenario == 'cancel') {
        await tester.tap(find.text('Annuler').last);
        await tester.pumpAndSettle();
        expect(calls, 0);
        expect(find.byType(SessionCelebration), findsNothing);
        return;
      }
      final confirm = find.widgetWithText(FilledButton, 'Clôturer');
      if (scenario == 'double') {
        final callback = tester.widget<FilledButton>(confirm).onPressed!;
        callback();
        callback();
        await tester.pump();
        expect(
          tester
              .widget<PrimaryButton>(
                find.widgetWithText(PrimaryButton, 'Clôturer la séance'),
              )
              .isLoading,
          isTrue,
        );
        gate.complete();
      } else if (scenario == 'routeChange') {
        await tester.tap(confirm);
        await tester.pump();
        unawaited(router.push<void>('/other'));
        await tester.pumpAndSettle();
        gate.complete();
      } else {
        await tester.tap(confirm);
      }
      await tester.pumpAndSettle();
      expect(calls, 1);
      if (scenario == 'routeChange') {
        expect(find.text('Other screen'), findsOneWidget);
        expect(find.byType(SessionCelebration), findsNothing);
        expect(find.text('Finance destination s'), findsNothing);
        return;
      }
      if (['failure', 'blocker', 'stale', 'reloadError'].contains(scenario)) {
        expect(find.byType(SessionCelebration), findsNothing);
        expect(find.text('Finance destination s'), findsNothing);
        expect(
          find.textContaining(
            scenario == 'reloadError' || scenario == 'stale'
                ? 'résumé'
                : 'Clôture',
            findRichText: true,
          ),
          findsWidgets,
        );
        return;
      }
      expect(find.byType(SessionCelebration), findsOneWidget);
      if (scenario == 'effectsDisabled') {
        expect(
          find.byKey(const ValueKey('celebration-confetti')),
          findsNothing,
        );
      }
      expect(
        tester
            .widget<SessionCelebration>(find.byType(SessionCelebration))
            .session
            .status,
        SessionStatus.closed,
      );
      expect(
        tester
            .widget<SessionCelebration>(find.byType(SessionCelebration))
            .session
            .scoreA,
        2,
      );
      if (scenario == 'groupChange') {
        scope.read(activeTeamIdProvider.notifier).state = 'other';
      }
      if (scenario == 'permissionLost') {
        financeAllowed = false;
        scope.invalidate(
          canWriteSessionProvider((domain: 'finance', sessionId: 's')),
        );
      }
      if (scenario == 'dismiss') {
        await tester.binding.handlePopRoute();
      } else {
        final next = find.widgetWithText(
          FilledButton,
          [
                'sportOnly',
                'effectsDisabled',
                'permissionError',
                'permissionLoading',
              ].contains(scenario)
              ? 'Continuer'
              : 'Continuer · Point financier',
        );
        await tester.ensureVisible(next);
        await tester.tap(next);
      }
      await tester.pumpAndSettle();
      final navigates = ['finance', 'double'].contains(scenario);
      expect(
        find.text('Finance destination s'),
        navigates ? findsOneWidget : findsNothing,
      );
    });
  }
}
