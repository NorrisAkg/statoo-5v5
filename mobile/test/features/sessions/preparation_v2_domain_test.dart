import 'package:flutter_test/flutter_test.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_preparation.dart';

import 'support/preparation_fixture.dart';

void main() {
  for (final item in [
    (DateTime(2026, 12, 31, 23, 59), DateTime(2027)),
    (DateTime(2024, 2, 28, 17), DateTime(2024, 2, 29)),
    (DateTime(2026, 2, 28, 17), DateTime(2026, 3)),
    (DateTime(2026, 3, 29, 8), DateTime(2026, 3, 30)),
    (DateTime(2030, 12, 31, 23), DateTime(2031)),
  ]) {
    test('V2 jour calendaire ${item.$1}', () {
      expect(preparationDay(item.$1, tomorrow: true), item.$2);
      expect(
        preparationDay(item.$1, tomorrow: false),
        DateTime(item.$1.year, item.$1.month, item.$1.day),
      );
    });
  }
  Session closed(String id, int day) => Session(
    id: id,
    playedAt: DateTime(2026, 12, day),
    status: SessionStatus.closed,
  );
  test('V2 sans historique ou seulement brouillons/futur : aucune reprise', () {
    expect(latestPlayedSession([], fixtureNow), isNull);
    expect(
      latestPlayedSession([
        Session(id: 'draft', playedAt: DateTime(2026)),
        closed('future', 32),
      ], fixtureNow),
      isNull,
    );
  });
  test('V2 dernier clôturé, ordre indépendant et égalité déterministe', () {
    final sessions = [
      closed('old', 28),
      closed('z', 30),
      closed('a', 30),
      closed('future', 32),
      Session(id: 'draft', playedAt: DateTime(2026, 12, 31)),
    ];
    expect(latestPlayedSession(sessions, fixtureNow)?.id, 'z');
    expect(latestPlayedSession(sessions.reversed, fixtureNow)?.id, 'z');
  });
  test('V2 présence : actifs du groupe, séance exacte, IDs uniques', () {
    final rows = PreparationRepository().participants;
    final ids = eligiblePreviousPlayers(
      'a',
      'last',
      preparationPlayers(),
      rows,
    );
    expect(ids, {'alice', 'bob', 'chloe'});
    expect(() => ids.add('extra'), throwsUnsupportedError);
  });
  for (final group in ['a', 'b', 'unknown']) {
    test('V2 aucune fuite de joueurs du groupe $group', () {
      final ids = eligiblePreviousPlayers(
        group,
        'last',
        preparationPlayers(),
        PreparationRepository().participants,
      );
      expect(
        ids,
        group == 'a'
            ? {'alice', 'bob', 'chloe'}
            : group == 'b'
            ? {'foreign'}
            : <String>{},
      );
    });
  }
  test('V2 vide / autre séance ne réutilise rien', () {
    expect(
      eligiblePreviousPlayers(
        'a',
        'empty',
        preparationPlayers(),
        PreparationRepository().participants,
      ),
      isEmpty,
    );
    expect(
      eligiblePreviousPlayers(
        'a',
        'last',
        [],
        PreparationRepository().participants,
      ),
      isEmpty,
    );
  });
}
