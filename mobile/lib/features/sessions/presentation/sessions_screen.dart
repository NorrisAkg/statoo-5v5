import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_bar_subtitle.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/status_badge.dart';
import '../../finance/application/finance_providers.dart';
import '../../shared/application/shared_providers.dart';
import '../../team/application/team_provider.dart';
import '../../team/presentation/team_switcher_bottom_sheet.dart';
import '../application/sessions_provider.dart';
import '../domain/session.dart';
import '../domain/session_financial_status.dart';
import '../domain/session_summary.dart';

class SessionsScreen extends ConsumerWidget {
  const SessionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(activeTeamIdProvider);
    if (group == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Séances')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Sélectionnez un groupe pour consulter les séances.'),
          ),
        ),
      );
    }
    final activeFilter = ref.watch(sessionsFilterProvider);
    final finance = ref.watch(historyFinancialStatusProvider);

    final sessionsAsync = ref.watch(sessionsListProvider);
    final allSessionsAsync = ref.watch(allSessionsProvider);
    final activeTeam = ref.watch(activeTeamProvider).value;

    final totalCount = !allSessionsAsync.isLoading && !allSessionsAsync.hasError
        ? allSessionsAsync.value?.length
        : null;
    final subtitleText =
        '${totalCount == null ? 'Chargement des séances…' : '$totalCount séances'}${activeTeam != null && !ref.watch(activeTeamProvider).isLoading && activeTeam.id == group ? ' · ${activeTeam.name}' : ''}';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Séances'),
        actions: [
          IconButton(
            icon: const Icon(Remix.arrow_left_right_line),
            tooltip: 'Changer de groupe',
            onPressed: () => showTeamSwitcher(context),
          ),
        ],
        bottom: buildAppBarSubtitle(context, subtitleText),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _buildFilters(
                  context,
                  ref,
                  activeFilter,
                  allSessionsAsync,
                  finance,
                ),
              ),
              const SizedBox(height: 8),
              if (!allSessionsAsync.hasError && finance.isLoading)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text('Suivi financier en chargement…'),
                )
              else if (!allSessionsAsync.hasError && finance.hasError)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Suivi financier indisponible.'),
                      TextButton(
                        onPressed: () {
                          ref
                            ..invalidate(financialPointsProvider)
                            ..invalidate(historyFinancialStatusProvider);
                        },
                        child: const Text('Réessayer le suivi financier'),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: sessionsAsync.when(
                  skipLoadingOnRefresh: false,
                  skipLoadingOnReload: false,
                  data: (sessions) {
                    if (sessions.isEmpty) {
                      return _buildEmptyState(
                        context,
                        ref,
                        activeFilter,
                        (totalCount ?? 0) > 0,
                      );
                    }
                    return _buildSessionsList(context, ref, sessions, group);
                  },
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, _) =>
                      activeFilter == 'financial' &&
                          finance.hasError &&
                          !allSessionsAsync.hasError
                      ? const SizedBox.shrink()
                      : AppErrorState(
                          message: 'Impossible de charger les séances.',
                          onRetry: () {
                            ref
                              ..invalidate(allSessionsProvider)
                              ..invalidate(sessionsListProvider);
                          },
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: ref.watch(canWriteProvider('sport'))
          ? FloatingActionButton(
              tooltip: 'Nouvelle séance',
              onPressed: () {
                if (ref.read(activeTeamIdProvider) == group &&
                    ref.read(canWriteProvider('sport'))) {
                  unawaited(context.push('/seances/nouvelle'));
                }
              },
              backgroundColor: context.colors.primary500,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              child: const Icon(Remix.add_line),
            )
          : null,
    );
  }

  Widget _buildFilters(
    BuildContext context,
    WidgetRef ref,
    String activeFilter,
    AsyncValue<List<SessionSummaryItem>> all,
    AsyncValue<Map<String, SessionFinancialStatus>> finance,
  ) {
    final sessions = all.isLoading || all.hasError ? null : all.value;
    final statuses = finance.isLoading || finance.hasError
        ? null
        : finance.value;
    final counts = <String, int?>{
      'all': sessions?.length,
      'live': sessions?.where((s) => s.isInProgress).length,
      'ranked': sessions?.where((s) => s.isRanked).length,
      'tournament': sessions
          ?.where((s) => s.session.sessionType == SessionType.tournament3)
          .length,
      'financial': sessions == null || statuses == null
          ? null
          : sessions
                .where(
                  (s) =>
                      statuses[s.session.id] == SessionFinancialStatus.pending,
                )
                .length,
      'friendly': sessions?.where((s) => !s.isRanked).length,
      'draft': sessions?.where((s) => s.isDraft).length,
    };
    const labels = {
      'all': 'Toutes',
      'live': 'En direct',
      'ranked': 'Classées',
      'tournament': 'Tournois',
      'financial': 'Point financier à faire',
      'friendly': 'Amicales',
      'draft': 'Brouillons',
    };
    return SingleChildScrollView(
      key: const Key('history_filters'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in labels.entries) ...[
            _buildFilterChip(
              context,
              ref,
              label: '${entry.value} (${counts[entry.key] ?? '—'})',
              filterKey: entry.key,
              isSelected: activeFilter == entry.key,
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildFilterChip(
    BuildContext context,
    WidgetRef ref, {
    required String label,
    required String filterKey,
    required bool isSelected,
  }) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: isSelected,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width - 32,
        ),
        child: Material(
          key: Key('sessions_filter_$filterKey'),
          color: isSelected
              ? colors.primary500.withValues(alpha: 0.15)
              : colors.background800,
          borderRadius: BorderRadius.circular(9999),
          child: InkWell(
            borderRadius: BorderRadius.circular(9999),
            onTap: () {
              ref.read(sessionsFilterProvider.notifier).selectFilter(filterKey);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(9999),
                border: Border.all(
                  color: isSelected ? colors.primary500 : colors.background700,
                  width: 1.5,
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  color: isSelected ? colors.primary400 : colors.foreground300,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    WidgetRef ref,
    String activeFilter,
    bool hasAnySessions,
  ) {
    if (!hasAnySessions) {
      return SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: AppCard(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Remix.football_line,
                    size: 56,
                    color: context.colors.primary500.withValues(alpha: 0.4),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Aucune séance pour le moment',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Créez votre première séance pour enregistrer les scores et statistiques de vos matchs.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: context.colors.foreground400,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 24),
                  if (ref.watch(canWriteProvider('sport')))
                    PrimaryButton(
                      label: 'Nouvelle séance',
                      icon: Remix.add_line,
                      onPressed: () => context.push('/seances/nouvelle'),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final message = switch (activeFilter) {
      'live' => 'Aucune séance en direct.',
      'tournament' => 'Aucun tournoi trouvé.',
      'financial' => 'Aucun point financier à faire.',
      'ranked' => 'Aucune séance classée trouvée.',
      'friendly' => 'Aucune séance amicale trouvée.',
      'draft' => 'Aucun brouillon en cours.',
      _ => 'Aucune séance trouvée.',
    };

    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: AppCard(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Remix.filter_3_line,
                  size: 48,
                  color: context.colors.foreground500,
                ),
                const SizedBox(height: 16),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  'Essayez un autre filtre pour afficher vos séances.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: context.colors.foreground400,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 24),
                OutlinedButton.icon(
                  icon: const Icon(Remix.refresh_line, size: 16),
                  label: const Text('Voir toutes les séances'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.colors.primary400,
                    side: BorderSide(
                      color: context.colors.primary500.withValues(alpha: 0.5),
                    ),
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 16,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    ref
                        .read(sessionsFilterProvider.notifier)
                        .selectFilter('all');
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSessionsList(
    BuildContext context,
    WidgetRef ref,
    List<SessionSummaryItem> sessions,
    String group,
  ) {
    final rows = <Object>[...sessions.where((s) => s.isInProgress)];
    String? lastMonth;
    for (final item in sessions.where((s) => !s.isInProgress)) {
      if (lastMonth != item.monthYearGroup) {
        lastMonth = item.monthYearGroup;
        rows.add(lastMonth);
      }
      rows.add(item);
    }
    return ListView.builder(
      key: const Key('history_list'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      itemCount: rows.length,
      itemBuilder: (context, index) {
        final row = rows[index];
        if (row is SessionSummaryItem) {
          return _buildSessionCard(context, ref, row, group);
        }
        return Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 12),
          child: Text(
            row as String,
            style: TextStyle(
              color: context.colors.foreground400,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: .5,
            ),
          ),
        );
      },
    );
  }

  Widget _buildSessionCard(
    BuildContext context,
    WidgetRef ref,
    SessionSummaryItem item,
    String group,
  ) {
    final session = item.session;
    final isDraft = item.isDraft;

    return Padding(
      key: Key('history_card_${session.id}'),
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: () {
          if (ref.read(activeTeamIdProvider) == group) {
            unawaited(context.push('/seances/${session.id}'));
          }
        },
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.colors.background900,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDraft
                  ? context.colors.primary500.withValues(alpha: 0.4)
                  : context.colors.background700,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    item.formattedDateTime,
                    style: TextStyle(
                      color: context.colors.foreground400,
                      fontSize: 13,
                    ),
                  ),
                  if (item.isInProgress)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: context.colors.warning.withValues(alpha: 0.15),
                        border: Border.all(
                          color: context.colors.warning.withValues(alpha: 0.5),
                        ),
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: Text(
                        'EN COURS',
                        style: TextStyle(
                          color: context.colors.warning,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    )
                  else if (item.isWaitingDraft)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: context.colors.foreground600),
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: Text(
                        'BROUILLON',
                        style: TextStyle(
                          color: context.colors.foreground400,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    )
                  else
                    const StatusBadge(status: BadgeStatus.closed),
                  if (!item.isRanked) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        border: Border.all(color: context.colors.foreground600),
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: Text(
                        'AMICAL',
                        style: TextStyle(
                          color: context.colors.foreground400,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                  if (item.hasGoalWarning)
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Icon(
                          Remix.error_warning_line,
                          color: context.colors.warning,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Buts',
                          style: TextStyle(
                            color: context.colors.warning,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (session.sessionType == SessionType.tournament3)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildTournamentPill(
                      context,
                      'A',
                      session.winsA,
                      context.colors.accent500,
                    ),
                    _buildTournamentPill(
                      context,
                      'B',
                      session.winsB,
                      context.colors.secondary500,
                    ),
                    _buildTournamentPill(
                      context,
                      'C',
                      session.winsC,
                      context.colors.primary500,
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: context.colors.background800,
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: const Text(
                        'Tournoi',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${item.playerCount} joueur${item.playerCount > 1 ? 's' : ''}',
                      style: TextStyle(
                        color: context.colors.foreground400,
                        fontSize: 12,
                      ),
                    ),
                  ],
                )
              else
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildTeamDot(context, context.colors.accent500, 'A'),
                        const SizedBox(width: 8),
                        Text(
                          '${session.scoreA ?? 0}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '–',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: context.colors.foreground600,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${session.scoreB ?? 0}',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _buildTeamDot(
                          context,
                          context.colors.secondary500,
                          'B',
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: context.colors.background800,
                        borderRadius: BorderRadius.circular(9999),
                      ),
                      child: Text(
                        item.playerCount > 0
                            ? (item.playerCount.isEven
                                  ? '${item.playerCount ~/ 2}v${item.playerCount ~/ 2}'
                                  : '${(item.playerCount + 1) ~/ 2}v${item.playerCount ~/ 2}')
                            : '5v5',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${item.playerCount} joueur${item.playerCount > 1 ? 's' : ''}',
                      style: TextStyle(
                        color: context.colors.foreground400,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              if (item.isInProgress) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () {
                    if (ref.read(activeTeamIdProvider) == group) {
                      unawaited(context.push('/seances/${session.id}'));
                    }
                  },
                  child: Text(
                    ref.watch(canWriteProvider('sport'))
                        ? 'Reprendre au bord du terrain'
                        : 'Voir la séance en cours',
                  ),
                ),
              ],
              _HistoryFinancialFooter(sessionId: session.id, group: group),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTeamDot(BuildContext context, Color color, String label) {
    return Container(
      width: MediaQuery.textScalerOf(context).scale(12) * 2,
      height: MediaQuery.textScalerOf(context).scale(12) * 2,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Text(
        label,
        style: TextStyle(
          color: context.colors.foreground50,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _buildTournamentPill(
    BuildContext context,
    String team,
    int wins,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: MediaQuery.textScalerOf(context).scale(10) * 1.6,
            height: MediaQuery.textScalerOf(context).scale(10) * 1.6,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: Text(
              team,
              style: TextStyle(
                color: context.colors.foreground50,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$wins V',
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryFinancialFooter extends ConsumerWidget {
  const _HistoryFinancialFooter({required this.sessionId, required this.group});
  final String sessionId;
  final String group;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(historyFinancialStatusProvider);
    if (status.isLoading || status.hasError) return const SizedBox.shrink();
    final value = status.value?[sessionId];
    if (value == null) return const SizedBox.shrink();
    final write = ref.watch(canWriteProvider('finance'));
    final label = switch (value) {
      SessionFinancialStatus.pending => 'Point financier à faire',
      SessionFinancialStatus.recorded => 'Point financier renseigné',
      SessionFinancialStatus.cancelled => 'Point financier annulé',
      SessionFinancialStatus.upcoming => 'Point financier à venir',
      SessionFinancialStatus.beforeOpening => 'Avant la reprise comptable',
    };
    final actionable =
        value == SessionFinancialStatus.pending ||
        value == SessionFinancialStatus.recorded ||
        value == SessionFinancialStatus.cancelled;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 12),
        Divider(color: context.colors.background700),
        Text(
          label,
          style: TextStyle(
            color: value == SessionFinancialStatus.pending
                ? context.colors.warning
                : context.colors.foreground300,
          ),
        ),
        if (actionable)
          TextButton(
            key: Key('history_finance_$sessionId'),
            onPressed: () {
              if (ref.read(activeTeamIdProvider) != group) return;
              unawaited(context.push('/seances/$sessionId/finances'));
            },
            child: Text(
              !write
                  ? 'Consulter le point financier'
                  : value == SessionFinancialStatus.pending
                  ? 'Renseigner le point financier'
                  : 'Ouvrir le point financier',
            ),
          ),
      ],
    );
  }
}
