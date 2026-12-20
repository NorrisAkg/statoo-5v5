import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../domain/group_records.dart';

class GroupRecordsSection extends StatelessWidget {
  const GroupRecordsSection({required this.records, this.onOpen, super.key});
  final List<FunRecord> records;
  final ValueChanged<FunRecord>? onOpen;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final record in records)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _Record(record: record, onOpen: onOpen),
        ),
    ],
  );
}

class _Record extends StatelessWidget {
  const _Record({required this.record, this.onOpen});
  final FunRecord record;
  final ValueChanged<FunRecord>? onOpen;
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (icon, accent) = switch (record.kind) {
      FunRecordKind.wildestMatch => (Remix.fire_fill, colors.secondary500),
      FunRecordKind.unbeaten => (Remix.shield_line, colors.primary500),
      FunRecordKind.closeGames => (Remix.hand_heart_line, colors.accent500),
      FunRecordKind.biggestWin => (Remix.trophy_line, colors.gold),
      FunRecordKind.drawKing => (Remix.scales_3_line, colors.accent500),
      FunRecordKind.topMatchAssists => (Remix.magic_line, colors.primary500),
    };
    final date = record.playedAt == null
        ? null
        : DateFormat('EEE d MMM yyyy', 'fr_FR').format(record.playedAt!);
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 24, color: accent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  record.title,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(color: accent, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            record.value,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(height:1.5,fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            record.subtitle,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: colors.foreground400),
          ),
          if (date != null) ...[
            const SizedBox(height: 4),
            Text(date, style: Theme.of(context).textTheme.bodySmall?.copyWith(height:1.5)),
          ],
          if (record.sessionId != null && onOpen != null)
            TextButton(
              key: Key('stats_record_${record.kind.name}'),
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: () => onOpen!(record),
              child: Text(
                date == null ? 'Voir la séance' : 'Voir la séance du $date',
              ),
            ),
        ],
      ),
    );
  }
}
