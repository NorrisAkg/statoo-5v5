import 'package:flutter/material.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/player_badges.dart';

class PlayerBadgesSection extends StatelessWidget {
  const PlayerBadgesSection({required this.badges, super.key});

  final List<PlayerBadge> badges;

  @override
  Widget build(BuildContext context) {
    final unlocked = badges.where((b) => b.unlocked).toList();
    if (unlocked.isEmpty) return const SizedBox.shrink();
    final colors = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'TROPHÉES & BADGES (${unlocked.length})',
          style: TextStyle(
            height:1.5, color: colors.foreground400,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final badge in unlocked) _BadgeTile(badge: badge),
          ],
        ),
      ],
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.badge});

  final PlayerBadge badge;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (icon, accent) = switch (badge.id) {
      PlayerBadgeId.hatTrick => (Remix.football_fill, colors.gold),
      PlayerBadgeId.playmaker => (Remix.magic_line, colors.accent500),
      PlayerBadgeId.winStreak => (Remix.fire_fill, colors.secondary500),
      PlayerBadgeId.cleanSheet => (Remix.shield_star_line, colors.primary500),
      PlayerBadgeId.ironMan => (Remix.calendar_check_line, colors.primary400),
      PlayerBadgeId.friendlyButcher => (Remix.flag_fill, colors.danger),
    };

    final showMultiplier = switch (badge.id) {
      PlayerBadgeId.winStreak => '${badge.count}V',
      PlayerBadgeId.ironMan => '${badge.count}',
      _ => badge.count > 1 ? '×${badge.count}' : null,
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: accent),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      badge.title,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        height:1.5, color: colors.foreground50,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (showMultiplier != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          showMultiplier,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(
                                height:1.5, color: accent,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ),
                  ],
                ),
                Text(
                  badge.description,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    height:1.5, color: colors.foreground400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
