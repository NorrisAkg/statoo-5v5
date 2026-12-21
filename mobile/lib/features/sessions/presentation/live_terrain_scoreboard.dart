import 'package:flutter/material.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/widgets/adaptive_row.dart';
import '../../../core/widgets/app_card.dart';
import '../domain/participation.dart';
import '../domain/session.dart';
import '../domain/session_summary.dart';
import '../domain/team_appearance.dart';
import 'session_team_colors.dart';

/// Read-only aggregates; every command delegates to the existing live journal.
class LiveTerrainScoreboard extends StatelessWidget {
  const LiveTerrainScoreboard({
    required this.session,
    required this.players,
    required this.dateLabel,
    required this.editable,
    required this.onGoal,
    required this.onWin,
    super.key,
  });
  final Session session;
  final List<SessionParticipantDetail> players;
  final String dateLabel;
  final bool editable;
  final ValueChanged<Team>? onGoal;
  final void Function(Team, int)? onWin;

  @override
  Widget build(BuildContext context) {
    final tournament = session.sessionType == SessionType.tournament3;
    final teams = [Team.a, Team.b, if (tournament) Team.c];
    final large = MediaQuery.textScalerOf(context).scale(16) > 24;
    final roster = players
        .where((p) => p.participation.sessionId == session.id)
        .toList();
    String goalsLabel(Team team) {
      final total =
          roster
              .where((p) => p.participation.team == team)
              .fold<int>(0, (n, p) => n + p.participation.goals) +
          [
            session.unassignedGoalsA,
            session.unassignedGoalsB,
            session.unassignedGoalsC,
          ][team.index];
      return '$total ${total == 1 ? 'but' : 'buts'}';
    }

    return Column(
      key: const ValueKey('live-terrain-scoreboard'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          large ? 'Séance en cours' : 'Tableau de score',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        Text(dateLabel, style: Theme.of(context).textTheme.bodySmall),
        Text(
          '${tournament ? 'Tournoi · 3 équipes' : 'Match · 2 équipes'} · ${session.isRanked ? 'Classé' : 'Amical'}',
        ),
        if (!editable)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Lecture seule · modifications indisponibles'),
          ),
        const SizedBox(height: 12),
        AdaptiveRow(
          minimumRowWidth: tournament ? 900 : 360,
          children: [
            for (final team in teams) ...[
              if (team != Team.a) const SizedBox(width: 12),
              Expanded(
                child: AppCard(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        Remix.shield_line,
                        color: session.teamColor(context, team),
                        size: 24,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        session.teamName(team),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${tournament ? [session.winsA, session.winsB, session.winsC][team.index] : [session.scoreA, session.scoreB][team.index] ?? '—'}',
                        key: ValueKey('terrain-value-${team.name}'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineLarge,
                      ),
                      Text(
                        tournament ? 'Victoires' : 'Buts',
                        textAlign: TextAlign.center,
                      ),
                      if (tournament)
                        Text(goalsLabel(team), textAlign: TextAlign.center),
                      if (editable) ...[
                        const SizedBox(height: 12),
                        Tooltip(
                          message:
                              'Ajouter un but pour ${session.teamName(team)}',
                          child: OutlinedButton.icon(
                            key: ValueKey('terrain-goal-${team.name}'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: onGoal == null
                                ? null
                                : () => onGoal!(team),
                            icon: const Icon(Remix.football_line, size: 18),
                            label: const Text(
                              '+ But',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                        if (tournament) ...[
                          const SizedBox(height: 8),
                          FilledButton.icon(
                            key: ValueKey('terrain-win-plus-${team.name}'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: onWin == null
                                ? null
                                : () => onWin!(team, 1),
                            icon: const Icon(Remix.add_line, size: 18),
                            label: const Text(
                              'Victoire',
                              textAlign: TextAlign.center,
                            ),
                          ),
                          const SizedBox(height: 4),
                          OutlinedButton.icon(
                            key: ValueKey('terrain-win-minus-${team.name}'),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed:
                                onWin == null ||
                                    [
                                          session.winsA,
                                          session.winsB,
                                          session.winsC,
                                        ][team.index] <=
                                        0
                                ? null
                                : () => onWin!(team, -1),
                            icon: const Icon(Remix.subtract_line, size: 18),
                            label: const Text(
                              'Retirer une victoire',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
