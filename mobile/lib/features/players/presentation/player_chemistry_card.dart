import 'package:flutter/material.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/player_avatar.dart';
import '../domain/player_chemistry.dart';

class PlayerChemistryCard extends StatelessWidget {
  const PlayerChemistryCard({required this.chemistry, super.key});

  final PlayerChemistry chemistry;

  @override
  Widget build(BuildContext context) {
    if (chemistry.isEmpty) return const SizedBox.shrink();
    final colors = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'CHIMIE & RIVALITÉS',
          style: TextStyle(
            color: colors.foreground400,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (chemistry.bestAlly != null)
                _PartnerTile(
                  partner: chemistry.bestAlly!,
                  label: 'Meilleur complice',
                  statLine:
                      '${(chemistry.bestAlly!.winRate * 100).round()} % victoires · ${chemistry.bestAlly!.matches} matchs',
                  icon: Remix.hand_heart_line,
                  accent: colors.primary500,
                ),
              if (chemistry.bestAlly != null && chemistry.nemesis != null) ...[
                const SizedBox(height: 12),
                Divider(height: 1, color: colors.background700),
                const SizedBox(height: 12),
              ],
              if (chemistry.nemesis != null)
                _PartnerTile(
                  partner: chemistry.nemesis!,
                  label: 'Bête noire',
                  statLine:
                      '${(chemistry.nemesis!.lossRate * 100).round()} % défaites · ${chemistry.nemesis!.matches} matchs',
                  icon: Remix.sword_line,
                  accent: colors.danger,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PartnerTile extends StatelessWidget {
  const _PartnerTile({
    required this.partner,
    required this.label,
    required this.statLine,
    required this.icon,
    required this.accent,
  });

  final ChemistryPartner partner;
  final String label;
  final String statLine;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final initial = partner.displayName.isNotEmpty
        ? partner.displayName.substring(0, 1).toUpperCase()
        : '?';

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        PlayerAvatar(
          source: partner.avatarUrl,
          initial: initial,
          baseColor: accent,
          size: 42,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Icon(icon, size: 15, color: accent),
                  Text(
                    label,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                partner.displayName,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: colors.foreground50,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                statLine,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.foreground400,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
