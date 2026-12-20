// QA-only widget harness. No production repositories, network, or application edits.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/core/widgets/player_avatar.dart';
import 'package:statoo/features/finance/application/finance_providers.dart';
import 'package:statoo/features/finance/domain/financial_report.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/players/presentation/players_screen.dart';
import 'package:statoo/features/ranking/application/ranking_providers.dart';
import 'package:statoo/features/ranking/domain/player_form.dart';
import 'package:statoo/features/ranking/presentation/form_pills_row.dart';
import 'package:statoo/features/ranking/presentation/standings_screen.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';
import 'package:statoo/features/sessions/presentation/live_stats_panel.dart';
import 'package:statoo/features/sessions/presentation/session_detail_screen.dart';
import 'package:statoo/features/sessions/presentation/sessions_screen.dart';
import 'package:statoo/features/sessions/presentation/team_tab_pill.dart';
import 'package:statoo/features/settings/application/settings_provider.dart';
import 'package:statoo/features/settings/presentation/settings_screen.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/stats/application/stats_providers.dart';
import 'package:statoo/features/team/application/team_provider.dart';
import 'package:statoo/features/team/domain/team_info.dart';
import 'package:statoo/features/team/presentation/team_switcher_bottom_sheet.dart';

import '../support/v2_layout_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(initializeV2Fonts);

  final screens = <String, Widget>{
    'players': const PlayersScreen(),
    'ranking': const StandingsScreen(),
    'settings': const SettingsScreen(),
    'switcher': const Scaffold(
      body: Align(
        alignment: Alignment.bottomCenter,
        child: TeamSwitcherBottomSheet(),
      ),
    ),
    'history': const SessionsScreen(),
    'detail-classic': const SessionDetailScreen(sessionId: 'detail'),
    'detail-tournament': const SessionDetailScreen(sessionId: 'detail'),
    'live': Scaffold(
      body: SingleChildScrollView(
        child: LiveStatsPanel(
          editable: true,
          session: Session(
            id: 'live',
            playedAt: DateTime(2026),
            teamNames: const {
              'A': 'Union des Collines',
              'B': 'Olympique du Parc',
            },
          ),
          players: const [],
        ),
      ),
    ),
  };
  for (final entry in screens.entries)
    for (final dark in [false, true]) {
      for (final width in [320.0, 393.0, 1440.0]) {
        for (final scale in [1.0, 1.3, 2.0]) {
          testWidgets('${entry.key} $width x$scale ${dark ? 'dark' : 'light'}', (
            tester,
          ) async {
            tester.view.physicalSize = Size(width, 852);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  allSessionsProvider.overrideWith(
                    (ref) => ref.watch(sessionsListProvider.future),
                  ),
                  historyFinancialStatusProvider.overrideWith(
                    (ref) async => {},
                  ),
                  financialReportProvider.overrideWith(
                    (ref) async => FinancialReport(
                      asOf: DateTime(2026),
                      cash: 0,
                      members: const {},
                    ),
                  ),
                  activeSessionIdProvider.overrideWith((ref) async => null),
                  sessionDetailProvider('detail').overrideWith(
                    (ref) async => Session(
                      id: 'detail',
                      playedAt: DateTime(2026),
                      status: SessionStatus.closed,
                      scoreA: 5,
                      scoreB: 3,
                      sessionType: entry.key == 'detail-tournament'
                          ? SessionType.tournament3
                          : SessionType.classic2,
                      teamNames: const {
                        'A': 'Union des Collines',
                        'B': 'Olympique du Parc',
                        'C': 'Association du mercredi',
                      },
                    ),
                  ),
                  sessionParticipantsProvider('detail')
                      .overrideWith((ref) async => []),
                  canWriteSessionProvider((
                    domain: 'sport',
                    sessionId: 'detail',
                  )).overrideWith((ref) async => false),
                  minPlayersPerSessionProvider.overrideWith(
                    () => MinPlayersNotifier(initialValue: 6),
                  ),
                  tournamentDrawPointsProvider.overrideWith(
                    () => TournamentDrawPointsNotifier(initialValue: 1),
                  ),
                  playersListProvider.overrideWith(V2Players.new),
                  deletablePlayerIdsProvider.overrideWith(
                    (ref) async => <String>{},
                  ),
                  canWriteProvider('members').overrideWithValue(true),
                  activeTeamProvider.overrideWith(V2Team.new),
                  allTeamsProvider.overrideWith(
                    (ref) async => const [
                      TeamInfo(id: 'qa', name: 'Statoo QA — Five du mercredi'),
                      TeamInfo(id: 'qa2', name: 'Futsal entreprise'),
                    ],
                  ),
                  teamCountsProvider('qa').overrideWith(
                    (ref) async => {'players': 14, 'sessions': 18},
                  ),
                  teamCountsProvider(
                    'qa2',
                  ).overrideWith((ref) async => {'players': 10, 'sessions': 5}),
                  standingsProvider.overrideWith((ref) async => standings),
                  playerFormsProvider.overrideWith(
                    (ref) async => {
                      for (final p in players)
                        p.id: const PlayerFormInfo(
                          recent: [
                            FormOutcome.win,
                            FormOutcome.win,
                            FormOutcome.draw,
                            FormOutcome.loss,
                            FormOutcome.win,
                          ],
                          rankDelta: 2,
                        ),
                    },
                  ),
                  groupTotalsProvider.overrideWith((ref) async => totals),
                  activeTeamIdProvider.overrideWith(
                    () => ActiveTeamIdNotifier(initialValue: 'qa'),
                  ),
                  canWriteProvider('sport').overrideWithValue(true),
                  liveJournalProvider('live').overrideWith((ref) async => []),
                  sessionsListProvider.overrideWith(
                    (ref) async => [
                      for (final kind in SessionType.values)
                        for (final status in SessionStatus.values)
                          SessionSummaryItem(
                            session: Session(
                              id: '${kind.name}-${status.name}',
                              playedAt: DateTime(2026, 12, 9, 20, 30),
                              sessionType: kind,
                              status: status,
                              scoreA: 123,
                              scoreB: 120,
                            ),
                            playerCount: 15,
                          ),
                    ],
                  ),
                ],
                child: MaterialApp(
                  theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: entry.value,
                ),
              ),
            );
            await tester.runAsync(GoogleFonts.pendingFonts);
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Aucun débordement autorisé',
            );
            if (entry.key == 'live') {
              expect(
                find.byType(FittedBox),
                findsNothing,
                reason:
                    'Les commandes et équipes ne doivent pas réduire le texte',
              );
            }
            if (entry.key.startsWith('detail') && width == 320 && scale == 2) {
              await tester.scrollUntilVisible(
                find.widgetWithText(TeamTabPill, 'Union des Collines'),
                200,
                scrollable: find.byType(Scrollable).first,
              );
              await tester.pumpAndSettle();
              expect(
                tester
                    .getSize(
                      find.descendant(
                        of: find.widgetWithText(
                          TeamTabPill,
                          'Union des Collines',
                        ),
                        matching: find.text('Union des Collines'),
                      ),
                    )
                    .width,
                greaterThan(140),
                reason: 'GT10 les pilules détail ne cassent pas les noms lettre par lettre',
              );
            }
            if (entry.key == 'ranking' && width == 393 && scale == 1) {
              for (final player in standings.take(3)) {
                final card = find.byKey(
                  Key('ranking_podium_${player.playerId}'),
                );
                final avatar = find.descendant(
                  of: card,
                  matching: find.byType(PlayerAvatar),
                );
                final rank = find.descendant(
                  of: card,
                  matching: find.text('#${player.rank}'),
                );
                expect(avatar, findsOneWidget);
                expect(rank, findsOneWidget);
                expect(
                  find.descendant(of: card, matching: find.text(player.name)),
                  findsOneWidget,
                );
                expect(
                  (tester.getCenter(avatar).dx - tester.getCenter(rank).dx)
                      .abs(),
                  lessThan(1),
                  reason: 'GT08 rang et avatar restent associés dans la même colonne du podium',
                );
                expect(
                  tester.getTopLeft(rank).dy,
                  greaterThanOrEqualTo(tester.getBottomLeft(avatar).dy),
                  reason:
                      'GT08 le rang ne recouvre pas le portrait dans le podium',
                );
              }
            }
            if (entry.key == 'history') {
              expect(
                find.ancestor(
                  of: find.text('123').first,
                  matching: find.byType(Row),
                ),
                findsWidgets,
                reason:
                    'GT09 chaque score reste associé visuellement à son équipe',
              );
            }
            if (entry.key == 'switcher') {
              expect(
                find.ancestor(
                  of: find.text(
                    'Basculez entre vos groupes, créez-en un ou rejoignez un groupe partagé.',
                  ),
                  matching: find.byType(Scrollable),
                ),
                findsWidgets,
                reason:
                    'GT11 l’aide ne consomme pas une zone fixe du sélecteur',
              );
            }
            if (entry.key == 'settings') {
              final label = find.text('Joueurs minimum requis');
              await tester.scrollUntilVisible(
                label,
                200,
                scrollable: find.byType(Scrollable).first,
              );
              await tester.pumpAndSettle();
              expect(
                tester.getSize(label).width,
                greaterThan(180),
                reason: 'Largeur suffisante pour des mots complets',
              );
            }
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump();
          });
        }
      }
    }
  testWidgets('GT01 cinq résultats restent des pastilles compactes', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(
          body: SizedBox(
            width: 300,
            child: FormPillsRow(
              form: PlayerFormInfo(
                recent: [
                  FormOutcome.win,
                  FormOutcome.draw,
                  FormOutcome.loss,
                  FormOutcome.win,
                  FormOutcome.win,
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.runAsync(GoogleFonts.pendingFonts);
    await tester.pumpAndSettle();
    final ys = find
        .text('V')
        .evaluate()
        .map((e) => tester.getTopLeft(find.byWidget(e.widget)).dy)
        .toSet();
    expect(
      ys.length,
      1,
      reason: 'Les résultats tiennent sur une ligne à largeur normale',
    );
  });
}
