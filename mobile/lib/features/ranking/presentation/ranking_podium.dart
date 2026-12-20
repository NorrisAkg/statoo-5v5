import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/player_avatar.dart';
import '../domain/player_form.dart';
import '../domain/standing_entry.dart';
import 'form_pills_row.dart';

/// A presentation of canonical ranks, never a second ranking calculation.
class RankingPodium extends StatelessWidget {
  const RankingPodium({required this.entries, required this.forms, super.key});
  final List<StandingEntry> entries;
  final Map<String, PlayerFormInfo> forms;

  @override
  Widget build(BuildContext context) => AppCard(
    key: const Key('ranking_podium'),
    padding: const EdgeInsets.all(12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Podium du championnat',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final columnWidth =
                (constraints.maxWidth - 8 * (entries.length - 1)) /
                entries.length;
            final inline = _fitsColumns(context, columnWidth);
            final ordered = [...entries]
              ..sort(
                (a, b) => inline
                    ? _visualPosition(a.rank).compareTo(_visualPosition(b.rank))
                    : a.rank.compareTo(b.rank),
              );
            Widget player(StandingEntry entry) => _PodiumPlayer(
              entry: entry,
              form: forms[entry.playerId],
              inline: inline,
            );
            if (!inline) {
              return Column(
                children: [
                  for (final entry in ordered) ...[
                    player(entry),
                    if (entry != ordered.last) const SizedBox(height: 12),
                  ],
                ],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final entry in ordered) ...[
                  Expanded(child: player(entry)),
                  if (entry != ordered.last) const SizedBox(width: 8),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Text(
          'Départage : points, victoires, matchs joués, nom.',
          style: Theme.of(context).textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );

  int _visualPosition(int rank) => switch (rank) {
    2 => 0,
    1 => 1,
    _ => 2,
  };

  bool _fitsColumns(BuildContext context, double width) {
    // Avoid breaking a name/number into syllables to force the visual podium.
    final scaler = MediaQuery.textScalerOf(context);
    if (width < scaler.scale(72)) return false;
    for (final entry in entries) {
      for (final item in [
        (entry.name, 14.0),
        if (entry.nickname?.isNotEmpty == true) ('« ${entry.nickname} »', 12.0),
        ('${entry.points} pts', 22.0),
      ]) {
        final painter = TextPainter(
          text: TextSpan(
            text: item.$1,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontSize: item.$2, fontWeight: FontWeight.w700),
          ),
          textDirection: Directionality.of(context),
          textScaler: scaler,
        )..layout();
        final fits = painter.width <= width - 8;
        painter.dispose();
        if (!fits) return false;
      }
    }
    return true;
  }
}

class _PodiumPlayer extends StatelessWidget {
  const _PodiumPlayer({
    required this.entry,
    required this.form,
    required this.inline,
  });
  final StandingEntry entry;
  final PlayerFormInfo? form;
  final bool inline;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final medal = switch (entry.rank) {
      1 => colors.gold,
      2 => colors.silver,
      _ => colors.bronze,
    };
    final title = switch (entry.rank) {
      1 => 'Or',
      2 => 'Argent',
      _ => 'Bronze',
    };
    final small = Theme.of(context).textTheme.bodySmall;
    return Semantics(
      container: true,
      sortKey: OrdinalSortKey(entry.rank.toDouble()),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: Key('ranking_podium_${entry.playerId}'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/joueurs/${entry.playerId}'),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 48),
            padding: EdgeInsets.symmetric(
              vertical: 4,
              horizontal: inline ? 4 : 0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (entry.rank == 1)
                  Icon(Remix.medal_line, color: medal, size: 24),
                Center(
                  child: PlayerAvatar(
                    source: entry.avatarUrl,
                    initial: entry.name.isEmpty
                        ? '?'
                        : entry.name.characters.first,
                    baseColor: medal,
                    size: entry.rank == 1 ? 56 : 48,
                    scaleInitialWithText: true,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  entry.name,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (entry.nickname?.isNotEmpty == true)
                  Text(
                    '« ${entry.nickname} »',
                    textAlign: TextAlign.center,
                    style: small,
                  ),
                if (!entry.isActive)
                  Text('Archivé', textAlign: TextAlign.center, style: small),
                const SizedBox(height: 8),
                Container(
                  constraints: BoxConstraints(
                    minHeight: inline
                        ? switch (entry.rank) {
                            1 => 128,
                            2 => 96,
                            _ => 80,
                          }
                        : 0,
                  ),
                  padding: EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: inline ? 4 : 0,
                  ),
                  decoration: BoxDecoration(
                    color: medal.withValues(alpha: 0.1),
                    border: Border.all(color: medal.withValues(alpha: 0.6)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '#${entry.rank}',
                        style: TextStyle(
                          color: medal,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(title, style: small?.copyWith(color: medal)),
                      Text(
                        '${entry.points} pts',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: colors.foreground50,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${entry.matchesPlayed} matchs',
                        textAlign: TextAlign.center,
                        style: small,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${entry.wins}V · ${entry.draws}N · ${entry.losses}D',
                  textAlign: TextAlign.center,
                  style: small,
                ),
                Text(
                  '${entry.goals} buts · ${entry.assists} passes',
                  textAlign: TextAlign.center,
                  style: small,
                ),
                if (form != null && form!.recent.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: FormPillsRow(form: form!),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
