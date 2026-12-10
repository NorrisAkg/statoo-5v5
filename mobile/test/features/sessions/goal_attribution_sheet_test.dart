import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/sessions/domain/participation.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';
import 'package:statoo/features/sessions/presentation/goal_attribution_sheet.dart';

SessionParticipantDetail _participant(String id, String name, Team team) {
  return SessionParticipantDetail(
    participation: Participation(
      id: id,
      sessionId: 's1',
      playerId: 'p_$id',
      team: team,
    ),
    playerName: name,
  );
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  final teamAPlayers = [
    _participant('part_lucas', 'Lucas', Team.a),
    _participant('part_karim', 'Karim', Team.a),
    _participant('part_mehdi', 'Mehdi', Team.a),
    _participant('part_theo', 'Théo', Team.a),
  ];

  group('Lot 2 — GoalAttributionSheet (Team-First 2-Step Flow)', () {
    testWidgets(
      'Step 1 -> Step 2: selecting scorer slides to Assist step excluding scorer and returns atomic goal+assist',
      (tester) async {
        Map<String, dynamic>? result;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    result = await showGoalAttributionSheet(
                      context: context,
                      team: Team.a,
                      teamName: 'Union des Collines',
                      teamColor: const Color(0xFF3B82F6),
                      players: teamAPlayers,
                    );
                  },
                  child: const Text('+ But Union'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('+ But Union'));
        await tester.pumpAndSettle();

        // Step 1: Buteur
        expect(find.text('1. Buteur'), findsOneWidget);
        expect(find.text('Lucas'), findsOneWidget);
        expect(find.text('Karim'), findsOneWidget);

        // Tap scorer Lucas -> transitions to Step 2: Passeur
        await tester.tap(find.text('Lucas'));
        await tester.pumpAndSettle();

        expect(find.text('2. Passeur'), findsOneWidget);
        expect(find.textContaining('But de Lucas'), findsOneWidget);
        // Scorer must be excluded from assist choices
        expect(find.byKey(const Key('assist_tile_part_lucas')), findsNothing);
        expect(find.byKey(const Key('assist_tile_part_karim')), findsOneWidget);

        // Tap Karim as assister -> closes sheet with atomic payload
        await tester.tap(find.byKey(const Key('assist_tile_part_karim')));
        await tester.pumpAndSettle();

        expect(result, isNotNull);
        expect(result!['type'], 'goal');
        expect(result!['team'], 'A');
        expect(result!['player'], 'part_lucas');
        expect(result!['assist'], 'part_karim');
        expect(result!['delta'], 1);
      },
    );

    testWidgets(
      'Step 2 solo goal: tapping "But solo (sans passeur)" returns goal without assister',
      (tester) async {
        Map<String, dynamic>? result;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    result = await showGoalAttributionSheet(
                      context: context,
                      team: Team.a,
                      teamName: 'Union des Collines',
                      teamColor: const Color(0xFF3B82F6),
                      players: teamAPlayers,
                    );
                  },
                  child: const Text('+ But Union'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('+ But Union'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Lucas'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('But solo (sans passeur)'));
        await tester.pumpAndSettle();

        expect(result, isNotNull);
        expect(result!['type'], 'goal');
        expect(result!['team'], 'A');
        expect(result!['player'], 'part_lucas');
        expect(result!['assist'], isNull);
        expect(result!['delta'], 1);
      },
    );

    testWidgets(
      'CSC skips Step 2 immediately and returns goal with ownGoal=true and no assister',
      (tester) async {
        Map<String, dynamic>? result;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    result = await showGoalAttributionSheet(
                      context: context,
                      team: Team.a,
                      teamName: 'Union des Collines',
                      teamColor: const Color(0xFF3B82F6),
                      players: teamAPlayers,
                    );
                  },
                  child: const Text('+ But Union'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('+ But Union'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('goal_csc_button')));
        await tester.pumpAndSettle();

        expect(result, isNotNull);
        expect(result!['type'], 'goal');
        expect(result!['team'], 'A');
        expect(result!['player'], isNull);
        expect(result!['assist'], isNull);
        expect(result!['delta'], 1);
        expect(result!['ownGoal'], isTrue);
      },
    );

    testWidgets(
      'Unattributed goal skips Step 2 immediately and returns goal with null scorer and assister',
      (tester) async {
        Map<String, dynamic>? result;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.darkTheme,
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () async {
                    result = await showGoalAttributionSheet(
                      context: context,
                      team: Team.a,
                      teamName: 'Union des Collines',
                      teamColor: const Color(0xFF3B82F6),
                      players: teamAPlayers,
                    );
                  },
                  child: const Text('+ But Union'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('+ But Union'));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('goal_unattributed_button')));
        await tester.pumpAndSettle();

        expect(result, isNotNull);
        expect(result!['type'], 'goal');
        expect(result!['team'], 'A');
        expect(result!['player'], isNull);
        expect(result!['assist'], isNull);
        expect(result!['delta'], 1);
      },
    );
  });
}
