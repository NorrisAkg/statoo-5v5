import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/ranking/domain/mvp_weights.dart';
import 'package:statoo/features/sessions/domain/match_mvp.dart';
import 'package:statoo/features/sessions/domain/participation.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';
import 'package:statoo/features/sessions/presentation/match_mvp_card.dart';
import 'package:statoo/features/sessions/presentation/match_summary_poster.dart';
import 'package:statoo/features/sessions/presentation/session_celebration.dart';

void main() {
  final classicSession = Session(
    id: 's1',
    playedAt: DateTime.utc(2026, 11, 22, 19, 30),
    status: SessionStatus.closed,
    scoreA: 4,
    scoreB: 2,
    result: MatchResult.teamA,
    teamNames: const {'A': 'Les Lions', 'B': 'Les Aigles'},
  );

  final participants = [
    const SessionParticipantDetail(
      participation: Participation(
        id: 'pt1',
        sessionId: 's1',
        playerId: 'p1',
        team: Team.a,
        goals: 3,
        assists: 1,
      ),
      playerName: 'Lucas',
    ),
    const SessionParticipantDetail(
      participation: Participation(
        id: 'pt2',
        sessionId: 's1',
        playerId: 'p2',
        team: Team.b,
        goals: 2,
      ),
      playerName: 'Karim',
    ),
  ];

  testWidgets('MatchMvpCard affiche le MOTM en thème clair à 320 dp / texte 200 % sans débordement', (tester) async {
    final mvps = computeMatchMvps(classicSession, participants);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 640),
          textScaler: TextScaler.linear(2.0),
        ),
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: MatchMvpCard(mvps: mvps, session: classicSession),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Homme du match'), findsOneWidget);
    expect(find.text('Lucas'), findsOneWidget);
    expect(find.textContaining('17'), findsOneWidget);
  });

  testWidgets('SessionCelebration affiche le MOTM et le bouton Partager le résumé quand fournis', (tester) async {
    var shared = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: SessionCelebration(
            session: classicSession,
            participants: participants,
            onShareSummary: () => shared = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Homme du match'), findsOneWidget);
    expect(find.text('Lucas'), findsOneWidget);
    expect(find.text('Partager le résumé'), findsOneWidget);

    await tester.tap(find.text('Partager le résumé'));
    await tester.pump();
    expect(shared, isTrue);
  });

  testWidgets('MatchSummaryPoster affiche groupe, score, buteurs et bandeau MOTM', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: MatchSummaryPoster(
              session: classicSession,
              participants: participants,
              groupName: 'FC Urban 5v5',
              formattedDate: 'dim. 22 nov. 2026',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('FC Urban 5v5'), findsOneWidget);
    expect(find.text('Les Lions'), findsOneWidget);
    expect(find.text('Les Aigles'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.textContaining('Lucas'), findsWidgets);
    expect(find.text('Homme du match'), findsOneWidget);
  });

  testWidgets('SessionCelebration et MatchSummaryPoster utilisent le barème MvpWeights personnalisé', (tester) async {
    const customWeights = MvpWeights(
      win: 5,
      draw: 2,
      loss: 0,
      goal: 1,
      assist: 6,
      yellowCard: 0.5,
      redCard: 1,
    );
    final customParticipants = [
      const SessionParticipantDetail(
        participation: Participation(
          id: 'pt1',
          sessionId: 's1',
          playerId: 'p1',
          team: Team.a,
          goals: 3, // 5 + 3 = 8
        ),
        playerName: 'Lucas',
      ),
      const SessionParticipantDetail(
        participation: Participation(
          id: 'pt2',
          sessionId: 's1',
          playerId: 'p2',
          team: Team.a,
          assists: 2, // 5 + 12 = 17
        ),
        playerName: 'Sofiane',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: SessionCelebration(
            session: classicSession,
            participants: customParticipants,
            mvpWeights: customWeights,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sofiane'), findsOneWidget);
    expect(find.text('17 pts'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: MatchSummaryPoster(
              session: classicSession,
              participants: customParticipants,
              groupName: 'FC Urban 5v5',
              formattedDate: 'dim. 22 nov. 2026',
              mvpWeights: customWeights,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sofiane'), findsOneWidget);
    expect(find.text('17 pts'), findsOneWidget);
  });
}
