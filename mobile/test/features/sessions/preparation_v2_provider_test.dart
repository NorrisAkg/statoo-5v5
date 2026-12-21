import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/sessions/application/session_preparation_provider.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';
import 'package:statoo/features/team/application/team_provider.dart';

import 'support/preparation_fixture.dart';

ProviderContainer container(
  PreparationRepository repo, {
  String? group = 'a',
}) => ProviderContainer(
  retry: (_, _) => null,
  overrides: [
    activeTeamIdProvider.overrideWith(
      () => ActiveTeamIdNotifier(initialValue: group),
    ),
    sessionsRepositoryProvider.overrideWithValue(repo),
    playersListProvider.overrideWith(
      () => PreparationPlayers(preparationPlayers()),
    ),
    preparationClockProvider.overrideWithValue(() => fixtureNow),
  ],
);
void main() {
  test('V2 reprise provider source réelle et requêtes scopées', () async {
    final repo = PreparationRepository();
    final c = container(repo);
    addTearDown(c.dispose);
    final value = await c.read(previousRosterProvider.future);
    expect(value?.sessionId, 'last');
    expect(value?.playerIds, {'alice', 'bob', 'chloe'});
    expect(repo.calls, ['history:a', 'session:a:last', 'roster:a:last']);
  });
  test('V2 sans groupe : zéro requête', () async {
    final repo = PreparationRepository();
    final c = container(repo, group: null);
    addTearDown(c.dispose);
    expect(await c.read(previousRosterProvider.future), isNull);
    expect(repo.calls, isEmpty);
  });
  for (final reason in ['empty', 'draft', 'future', 'deleted']) {
    test('V2 source indisponible $reason bloque la reprise', () async {
      final repo = PreparationRepository();
      if (reason == 'empty') repo.summaries = [];
      if (reason == 'draft') {
        repo.summaries = [
          SessionSummaryItem(
            session: Session(id: 'draft', playedAt: DateTime(2026)),
            playerCount: 10,
          ),
        ];
      }
      if (reason == 'future') {
        repo.summaries = [
          SessionSummaryItem(
            session: Session(
              id: 'future',
              playedAt: DateTime(2027),
              status: SessionStatus.closed,
            ),
            playerCount: 10,
          ),
        ];
      }
      if (reason == 'deleted') repo.deleted = true;
      final c = container(repo);
      addTearDown(c.dispose);
      expect(await c.read(previousRosterProvider.future), isNull);
      expect(repo.calls.any((call) => call.startsWith('roster:')), isFalse);
    });
  }
  test('V2 erreur puis réessai depuis le repository', () async {
    final repo = PreparationRepository()..fail = true;
    final c = container(repo);
    addTearDown(c.dispose);
    await expectLater(c.read(previousRosterProvider.future), throwsA(anything));
    repo.fail = false;
    c
      ..invalidate(allSessionsProvider)
      ..invalidate(previousRosterProvider);
    expect(
      (await c.read(previousRosterProvider.future))?.playerIds,
      hasLength(3),
    );
  });
  test('V2 réponse A tardive après passage à B ne remplace pas B', () async {
    final gate = Completer<List<SessionSummaryItem>>();
    final repo = PreparationRepository()..historyGate = gate;
    final c = container(repo);
    addTearDown(c.dispose);
    final values = <String?>[];
    final sub = c.listen(previousRosterProvider, (_, next) {
      if (next.hasValue) values.add(next.value?.sessionId);
    });
    addTearDown(sub.close);
    await Future<void>.delayed(Duration.zero);
    c.read(activeTeamIdProvider.notifier).state = 'b';
    repo
      ..historyGate = null
      ..summaries = [
        SessionSummaryItem(
          session: Session(
            id: 'b-last',
            playedAt: DateTime(2026, 12, 29),
            status: SessionStatus.closed,
          ),
          playerCount: 1,
        ),
      ]
      ..participants = [preparationParticipant('foreign', session: 'b-last')];
    final result = await c.read(previousRosterProvider.future);
    expect(result?.sessionId, 'b-last');
    expect(result?.playerIds, {'foreign'});
    gate.complete([
      SessionSummaryItem(
        session: Session(
          id: 'a-last',
          playedAt: DateTime(2026, 12, 30),
          status: SessionStatus.closed,
        ),
        playerCount: 4,
      ),
    ]);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(previousRosterProvider).value?.sessionId, 'b-last');
    expect(values, isNot(contains('a-last')));
    expect(repo.calls.where((s) => s.contains('a-last')), isEmpty);
  });
}
