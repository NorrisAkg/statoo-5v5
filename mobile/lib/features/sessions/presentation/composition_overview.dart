import 'package:flutter/material.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_row.dart';
import '../../../core/widgets/app_card.dart';
import '../domain/participation.dart';
import '../domain/session.dart';
import '../domain/team_appearance.dart';

class CompositionOverview extends StatelessWidget {
  const CompositionOverview({
    required this.type,
    required this.names,
    required this.colors,
    required this.counts,
    required this.unassigned,
    required this.hasAssignments,
    this.onDraw,
    this.onClear,
    super.key,
  });
  final SessionType type;
  final Map<String, String> names;
  final Map<String, int> colors;
  final Map<String, int> counts;
  final int unassigned;
  final bool hasAssignments;
  final VoidCallback? onDraw;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final tournament = type == SessionType.tournament3;
    final teams = [Team.a, Team.b, if (tournament) Team.c];
    return AppCard(
      key: const ValueKey('composition-overview'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Équipes et effectifs',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          AdaptiveRow(
            minimumRowWidth: tournament ? 660 : 320,
            children: [
              for (final team in teams) ...[
                if (team != Team.a) const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: context.colors.background800,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: Color(
                          colors[teamKey(team)] ?? defaultTeamColor(team),
                        ).withValues(alpha: .5),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${tournament ? 'Éq.' : 'Équipe'} ${teamKey(team)}: ${counts[teamKey(team)] ?? 0}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          effectiveTeamName(team, names),
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Text(
            counts.values.fold<int>(0, (sum, value) => sum + value) +
                        unassigned ==
                    0
                ? 'Sélectionnez les joueurs présents.'
                : unassigned > 0
                ? '${tournament ? 'Reste' : 'À placer'}: $unassigned'
                : 'Tous les présents sont affectés',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          AdaptiveRow(
            minimumRowWidth: 312,
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('composition-draw'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: onDraw,
                  icon: const Icon(Remix.shuffle_line, size: 18),
                  label: Text(
                    hasAssignments ? 'Relancer le tirage' : 'Tirer au sort',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextButton(
                  key: const ValueKey('composition-clear'),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: onClear,
                  child: const Text(
                    'Effacer les affectations',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Les présents et identités restent inchangés.',
            style: Theme.of(context).textTheme.bodySmall,
            textAlign: TextAlign.start,
          ),
        ],
      ),
    );
  }
}
