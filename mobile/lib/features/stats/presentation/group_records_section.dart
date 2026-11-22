import 'package:flutter/material.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/responsive_grid.dart';
import '../domain/group_records.dart';

class GroupRecordsSection extends StatelessWidget {
  const GroupRecordsSection({required this.records, super.key});

  final List<FunRecord> records;

  @override
  Widget build(BuildContext context) {
    if (records.isEmpty) return const SizedBox.shrink();
    final colors = context.colors;

    return ResponsiveGrid(
      children: [
        for (final record in records)
          _FunRecordCard(record: record, colors: colors),
      ],
    );
  }
}

class _FunRecordCard extends StatelessWidget {
  const _FunRecordCard({required this.record, required this.colors});

  final FunRecord record;
  final AppColorsExtension colors;

  @override
  Widget build(BuildContext context) {
    final (icon, accent) = switch (record.kind) {
      FunRecordKind.wildestMatch => (Remix.fire_fill, colors.secondary500),
      FunRecordKind.biggestWin => (Remix.trophy_line, colors.gold),
      FunRecordKind.drawKing => (Remix.scales_3_line, colors.accent500),
      FunRecordKind.topMatchAssists => (Remix.magic_line, colors.primary500),
    };

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  record.title,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: colors.foreground400,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            record.value,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: colors.foreground50,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            record.subtitle,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: colors.foreground400,
            ),
          ),
        ],
      ),
    );
  }
}
