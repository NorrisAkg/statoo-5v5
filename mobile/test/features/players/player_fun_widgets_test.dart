import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/players/domain/player_badges.dart';
import 'package:statoo/features/players/domain/player_chemistry.dart';
import 'package:statoo/features/players/presentation/player_badges_section.dart';
import 'package:statoo/features/players/presentation/player_chemistry_card.dart';

void main() {
  testWidgets('PlayerBadgesSection et PlayerChemistryCard s’affichent sans débordement à 320 dp / 200 %', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const badges = [
      PlayerBadge(
        id: PlayerBadgeId.hatTrick,
        title: 'Hat-trick',
        description: '3+ buts en un match',
        count: 2,
        unlocked: true,
      ),
      PlayerBadge(
        id: PlayerBadgeId.winStreak,
        title: 'Série de feu',
        description: '3 victoires de suite',
        count: 4,
        unlocked: true,
      ),
    ];

    const chemistry = PlayerChemistry(
      bestAlly: ChemistryPartner(
        playerId: 'p2',
        displayName: 'Lucas',
        matches: 4,
        wins: 3,
        losses: 1,
        draws: 0,
      ),
      nemesis: ChemistryPartner(
        playerId: 'p3',
        displayName: 'Mehdi',
        matches: 3,
        wins: 0,
        losses: 3,
        draws: 0,
      ),
    );

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 700),
          textScaler: TextScaler.linear(2.0),
        ),
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: const [
                  PlayerBadgesSection(badges: badges),
                  SizedBox(height: 16),
                  PlayerChemistryCard(chemistry: chemistry),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Hat-trick'), findsOneWidget);
    expect(find.text('Série de feu'), findsOneWidget);
    expect(find.text('Meilleur complice'), findsOneWidget);
    expect(find.text('Lucas'), findsOneWidget);
    expect(find.text('Bête noire'), findsOneWidget);
    expect(find.text('Mehdi'), findsOneWidget);
  });
}
