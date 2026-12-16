import 'package:flutter/material.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../domain/match_mvp.dart';
import '../domain/session.dart';
import '../domain/team_appearance.dart';
import 'session_team_colors.dart';

class MatchMvpCard extends StatelessWidget {
  const MatchMvpCard({
    required this.mvps,
    required this.session,
    this.compact = false,
    super.key,
  });

  final List<MatchMvp> mvps;
  final Session session;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (mvps.isEmpty) return const SizedBox.shrink();
    final colors = context.colors;
    final title = mvps.length > 1 ? 'Hommes du match' : 'Homme du match';

    return Container(
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.gold.withValues(alpha: 0.16), colors.background900],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.gold.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(Remix.vip_crown_line, color: colors.gold, size: 18),
              Text(
                title,
                style: Theme.of(context).textTheme.labelLarge
                    ?.copyWith(color: colors.gold, fontWeight: FontWeight.w700),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.gold.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  mvps.first.formattedScore,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.gold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < mvps.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _MvpPlayerRow(mvp: mvps[i], session: session),
          ],
        ],
      ),
    );
  }
}

class _MvpPlayerRow extends StatelessWidget {
  const _MvpPlayerRow({required this.mvp, required this.session});

  final MatchMvp mvp;
  final Session session;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final teamColor = session.teamColor(context, mvp.team);
    final teamName = effectiveTeamName(mvp.team, session.teamNames);
    final initial = mvp.displayName.isNotEmpty
        ? mvp.displayName.substring(0, 1)
        : '?';

    final children = <Widget>[
      InitialAvatar(initial: initial, baseColor: teamColor, size: 38),
      const SizedBox(width: 10),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              mvp.displayName,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: colors.foreground50,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  teamName,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: teamColor, fontWeight: FontWeight.w600),
                ),
                if (mvp.goals > 0)
                  _StatChip(
                    icon: Remix.football_line,
                    label: mvp.goals > 1 ? '×${mvp.goals}' : '1 but',
                    color: colors.foreground200,
                  ),
                if (mvp.assists > 0)
                  _StatChip(
                    icon: Remix.magic_line,
                    label: mvp.assists > 1
                        ? '${mvp.assists} passes'
                        : '1 passe',
                    color: colors.foreground400,
                  ),
              ],
            ),
          ],
        ),
      ),
    ];
    // AlertDialog measures intrinsic sizes: keep this branch free of LayoutBuilder.
    final stacked =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(16) > 20;
    if (stacked) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final child in children)
            if (child is Expanded)
              child.child
            else if (child is SizedBox)
              const SizedBox(height: 10)
            else
              child,
        ],
      );
    }
    return Row(children: children);
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 3),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: color, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
