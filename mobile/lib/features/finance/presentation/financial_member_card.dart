import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/responsive_grid.dart';
import '../../players/domain/player.dart';
import '../domain/financial_report.dart';
import 'finance_format.dart';

class FinancialMemberCard extends StatelessWidget {
  const FinancialMemberCard({
    required this.player,
    required this.position,
    required this.complete,
    required this.onTap,
    super.key,
  });
  final Player player;
  final MemberFinancialPosition position;
  final bool complete;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    Widget badge(String text, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        border: Border.all(color: color.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: color, fontWeight: FontWeight.w600),
      ),
    );
    Widget amount(int value, String label, {bool signed = false}) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: colors.foreground400),
        ),
        const SizedBox(height: 4),
        Text(
          '${financeMoney(value, signed: signed)} F',
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
    return AppCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        key: ValueKey('member-${player.id}'),
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                player.name,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              if (player.nickname?.isNotEmpty == true)
                Text(
                  '« ${player.nickname} »',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              if (!player.isActive)
                Text(
                  'Membre archivé',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colors.foreground400),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (position.amountToSettle > 0)
                    badge(
                      'Reste à régler : ${financeMoney(position.amountToSettle)} F',
                      colors.danger,
                    ),
                  if (position.advance > 0)
                    badge(
                      'Avance : ${financeMoney(position.advance, signed: true)} F',
                      colors.secondary400,
                    ),
                  if (position.amountToSettle == 0 && position.advance == 0)
                    badge(
                      complete ? 'À jour' : 'À compléter',
                      complete ? colors.primary400 : colors.warning,
                    ),
                  if (!complete) badge('Provisoire', colors.warning),
                ],
              ),
              if (position.penaltyDebt > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Pénalités impayées : ${financeMoney(position.penaltyDebt)} F',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 12),
              ResponsiveGrid(
                maxColumns: 3,
                minItemWidth: 100,
                spacing: 8,
                children: [
                  amount(position.paid, 'Payé'),
                  amount(position.expected, 'Attendu'),
                  amount(position.difference, 'Écart', signed: true),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
