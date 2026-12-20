import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/responsive_grid.dart';
import '../../team/application/team_provider.dart';
import '../application/stats_providers.dart';
import '../domain/group_records.dart';
import '../domain/group_stats.dart';
import 'group_records_section.dart';

String _integer(int value) =>
    NumberFormat.decimalPattern('fr_FR')
        .format(value)
        .replaceAll('\u202f', ' ')
        .replaceAll('\u00a0', ' ');
String _decimal(double? value) =>
    value == null ? '—' : NumberFormat('0.0', 'fr_FR').format(value);

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(activeTeamIdProvider);
    final style =
        Theme.of(context).appBarTheme.titleTextStyle ??
        Theme.of(context).textTheme.titleLarge!;
    final width = math.max<double>(1, MediaQuery.sizeOf(context).width - 136);
    final painter = TextPainter(
      text: TextSpan(text: 'Statistiques du groupe', style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: width);
    final height = math.max<double>(56, painter.height + 16);
    painter.dispose();
    final snapshot = group == null ? null : ref.watch(groupStatsProvider);
    Future<void> reload() async {
      if (!context.mounted ||
          ref.read(activeTeamIdProvider) != group ||
          group == null) {
        return;
      }
      ref
        ..invalidate(groupTotalsProvider)
        ..invalidate(groupStatsProvider);
      try {
        await ref.read(groupStatsProvider.future);
      } on Object catch (_) {
        // The AsyncValue renders the recoverable error; refresh must finish too.
      }
    }

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: height,
        centerTitle: false,
        title: DefaultTextStyle(
          style: style,
          overflow: TextOverflow.visible,
          child: const Text('Statistiques du groupe'),
        ),
        actions: [
          if (group != null)
            IconButton(
              tooltip: 'Actualiser les statistiques',
              onPressed: snapshot!.isLoading ? null : () => unawaited(reload()),
              icon: const Icon(Remix.refresh_line),
            ),
        ],
      ),
      body: group == null
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Sélectionnez un groupe pour consulter les statistiques.',
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1040),
                child: RefreshIndicator(
                  onRefresh: reload,
                  color: context.colors.primary500,
                  child: snapshot!.when(
                    skipLoadingOnReload: false,
                    skipLoadingOnRefresh: false,
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                    error: (_, _) => AppErrorState(
                      message: 'Impossible de charger les statistiques.',
                      onRetry: () => unawaited(reload()),
                    ),
                    data: (stats) => _dashboard(context, stats, (record) {
                      if (context.mounted &&
                          ref.read(activeTeamIdProvider) == group &&
                          record.sessionId != null) {
                        unawaited(context.push('/seances/${record.sessionId}'));
                      }
                    }),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _dashboard(
    BuildContext context,
    GroupStats stats,
    ValueChanged<FunRecord> onOpen,
  ) {
    final totals = stats.totals;
    return ListView(
      key: const Key('stats_list'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        if (totals.totalSessions == 0) ...[
          const AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Aucune séance clôturée'),
                SizedBox(height: 8),
                Text(
                  'Les statistiques apparaîtront après la clôture de votre première séance.',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        ResponsiveGrid(
          children: [
            _Kpi(
              key: const Key('stats_kpi_sessions'),
              label: 'Séances jouées',
              value: _integer(totals.totalSessions),
              description:
                  '${_integer(totals.rankedSessions)} classées · ${_integer(totals.friendlySessions)} amicales',
              icon: Remix.calendar_event_line,
            ),
            _Kpi(
              key: const Key('stats_kpi_goals'),
              label: 'Buts marqués',
              value: stats.goalsKnown ? _integer(totals.totalGoals) : '—',
              description: stats.goalsKnown
                  ? 'moy. ${totals.totalSessions == 0 ? '—' : _decimal(totals.avgGoalsPerSession)} / séance'
                  : 'Score manquant · total non vérifiable',
              icon: Remix.football_line,
              highlight: true,
            ),
            _Kpi(
              key: const Key('stats_kpi_assists'),
              label: 'Passes décisives',
              value: _integer(totals.totalAssists),
              description: stats.assistedPercent == null
                  ? 'Part des buts avec passe : —'
                  : '${_decimal(stats.assistedPercent)} % des buts avec passe enregistrée',
              icon: Remix.magic_line,
            ),
            _Kpi(
              key: const Key('stats_kpi_mobilized'),
              label: 'Joueurs mobilisés',
              value: _integer(stats.mobilizedPlayers),
              description:
                  'moy. ${_decimal(stats.averageAttendance)} / séance\n${_integer(totals.activePlayers)} actifs · ${_integer(totals.totalPlayers)} inscrits',
              icon: Remix.team_line,
            ),
          ],
        ),
        const SizedBox(height: 24),
        Column(
          key: const Key('stats_records'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Records du groupe',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            if (stats.records.isEmpty)
              const AppCard(
                child: Text('Aucun record disponible pour le moment.'),
              )
            else
              GroupRecordsSection(records: stats.records, onOpen: onOpen),
          ],
        ),
        const SizedBox(height: 24),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Discipline et intégrité',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 16,
                runSpacing: 8,
                children: [
                  Text(
                    '${_integer(totals.totalYellowCards)} cartons jaunes',
                    style: TextStyle(color: context.colors.card),
                  ),
                  Text(
                    '${_integer(totals.totalRedCards)} cartons rouges',
                    style: TextStyle(color: context.colors.danger),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _Integrity(stats: stats),
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({
    required this.label,
    required this.value,
    required this.description,
    required this.icon,
    this.highlight = false,
    super.key,
  });
  final String label;
  final String value;
  final String description;
  final IconData icon;
  final bool highlight;
  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
            ),
            const SizedBox(width: 8),
            Icon(icon, size: 20, color: context.colors.primary500),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          value,
          style: Theme.of(context).textTheme.headlineLarge?.copyWith(
            height: 1.5,
            fontWeight: FontWeight.w800,
            color: highlight
                ? context.colors.primary500
                : context.colors.foreground50,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          description,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(height: 1.5, color: context.colors.foreground400),
        ),
      ],
    ),
  );
}

class _Integrity extends StatelessWidget {
  const _Integrity({required this.stats});
  final GroupStats stats;
  @override
  Widget build(BuildContext context) {
    final warning =
        stats.sessionsToCheck > 0 || stats.invalidParticipations > 0;
    final label = stats.totals.totalSessions == 0
        ? 'Aucune séance à vérifier.'
        : warning
        ? stats.sessionsToCheck == 0
              ? 'Participations à vérifier'
              : '${stats.sessionsToCheck} séance${stats.sessionsToCheck > 1 ? 's' : ''} à vérifier'
        : stats.integrityVerified
        ? '100 % des scores classiques correspondent aux buteurs'
        : 'Buts de tournoi déclarés : aucun score indépendant à comparer.';
    final color = warning
        ? context.colors.warning
        : stats.integrityVerified
        ? context.colors.primary500
        : context.colors.foreground400;
    return Container(
      key: const Key('stats_integrity'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: .4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            warning
                ? Remix.error_warning_line
                : stats.integrityVerified
                ? Remix.shield_check_line
                : Remix.information_line,
            color: color,
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
          if (warning) ...[
            const SizedBox(height: 8),
            const Text(
              'Contrôle par séance et par équipe : scores, buts attribués et passes enregistrées.',
            ),
          ],
          if (stats.unassignedGoals > 0)
            Text(
              '${_integer(stats.unassignedGoals)} buts explicitement sans buteur.',
            ),
          if (!stats.goalsKnown)
            const Text(
              'Score manquant : total et moyenne des buts non vérifiables.',
            ),
          if (stats.invalidParticipations > 0)
            Text(
              '${_integer(stats.invalidParticipations)} participations incohérentes exclues des indicateurs.',
            ),
          if (stats.tournamentSessions > 0 && stats.classicSessions > 0)
            const Text(
              'Tournois : buts déclarés, sans score indépendant à comparer.',
            ),
        ],
      ),
    );
  }
}
