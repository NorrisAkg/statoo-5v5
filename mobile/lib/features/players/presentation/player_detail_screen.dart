import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/player_avatar.dart';
import '../../../core/widgets/responsive_grid.dart';
import '../../shared/application/shared_providers.dart';
import '../../team/application/team_provider.dart';
import '../application/players_provider.dart';
import '../domain/player.dart';
import '../domain/player_badge_progress.dart';
import '../domain/player_badges.dart';
import '../domain/player_detail_data.dart';
import 'edit_player_bottom_sheet.dart';
import 'player_badges_section.dart';
import 'player_chemistry_card.dart';

class PlayerDetailScreen extends ConsumerWidget {
  const PlayerDetailScreen({required this.playerId, super.key});
  final String playerId;
  bool _owns(BuildContext context, WidgetRef ref, Player player) =>
      context.mounted && ref.read(activeTeamIdProvider) == player.teamId;
  bool _manage(BuildContext context, WidgetRef ref, Player player) =>
      _owns(context, ref, player) &&
      ref.read(canWriteProvider('members')) &&
      ref.read(sharedServiceProvider).canWrite(player.teamId, 'members');
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(activeTeamProvider);
    final group = ref.watch(activeTeamIdProvider);
    if (group == null) {
      return Scaffold(
        appBar: _bar(context, []),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Sélectionnez un groupe pour consulter ce profil.'),
          ),
        ),
      );
    }
    final source = ref.watch(playerDetailProvider(playerId));
    return source.when(
      skipLoadingOnRefresh: false,
      skipLoadingOnReload: false,
      loading: () => Scaffold(
        appBar: _bar(context, []),
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Scaffold(
        appBar: _bar(context, []),
        body: AppErrorState(
          message: 'Impossible de charger ce joueur.',
          onRetry: () => ref.invalidate(playerDetailProvider(playerId)),
        ),
      ),
      data: (player) {
        if (player == null || player.teamId != group) {
          return Scaffold(
            appBar: _bar(context, []),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Joueur introuvable'),
                  TextButton(
                    onPressed: () => context.go('/joueurs'),
                    child: const Text('Retour à la liste des joueurs'),
                  ),
                ],
              ),
            ),
          );
        }
        final stats = ref.watch(playerStatsProvider(playerId));
        final history = ref.watch(playerMatchHistoryProvider(playerId));
        final deletable = ref.watch(canDeletePlayerProvider(playerId));
        final writable = ref.watch(canWriteProvider('members'));
        final statsValue = stats.isLoading || stats.hasError
            ? null
            : stats.value;
        List<PlayerMatchHistoryItem>? ownHistory;
        List<PlayerBadgeProgress>? progress;
        var corruptHistory = false;
        if (!history.isLoading && !history.hasError && history.value != null) {
          ownHistory =
              history.value!.where((m) => m.playerId == player.id).toList()
                ..sort((a, b) {
                  final date = b.playedAt.compareTo(a.playedAt);
                  return date != 0 ? date : b.sessionId.compareTo(a.sessionId);
                });
          try {
            progress = computePlayerBadgeProgress(
              ownHistory,
              playerId: player.id,
            );
          } on FormatException {
            corruptHistory = true;
            ownHistory = null;
          }
        }
        final canDelete =
            !deletable.isLoading &&
            !deletable.hasError &&
            deletable.value == true &&
            statsValue != null &&
            statsValue.appearances == 0 &&
            ownHistory != null &&
            ownHistory.isEmpty;
        final next = progress == null ? null : nextPlayerBadge(progress);
        final badges = ownHistory == null
            ? <PlayerBadge>[]
            : computePlayerBadges(ownHistory);
        return Scaffold(
          appBar: _bar(context, [
            if (writable) ...[
              IconButton(
                tooltip: 'Modifier le joueur',
                icon: const Icon(Remix.pencil_line),
                onPressed: () => unawaited(_edit(context, ref, player)),
              ),
              if (canDelete)
                IconButton(
                  tooltip: 'Supprimer le joueur',
                  icon: const Icon(Remix.delete_bin_line),
                  onPressed: () =>
                      unawaited(_confirm(context, ref, player, delete: true)),
                ),
            ],
          ]),
          body: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: ListView(
                key: const Key('profile_list'),
                padding: const EdgeInsets.all(16),
                children: [
                  _header(context, player, statsValue),
                  const SizedBox(height: 16),
                  if (stats.isLoading)
                    const AppCard(child: Text('Statistiques en chargement…'))
                  else if (stats.hasError)
                    _error(
                      'Statistiques indisponibles.',
                      'Réessayer les statistiques',
                      () => ref.invalidate(playerStatsProvider(playerId)),
                    )
                  else if (statsValue != null)
                    _synthesis(context, statsValue),
                  const SizedBox(height: 16),
                  if (ownHistory != null) ...[
                    if (badges.any((b) => b.unlocked))
                      PlayerBadgesSection(badges: badges),
                    const SizedBox(height: 12),
                    if (next != null)
                      AppCard(
                        key: const Key('profile_next_badge'),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Prochain badge',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              next.badge.title,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${next.current}/${next.target}',
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(height: 1.5),
                            ),
                            Text(next.explanation),
                            const SizedBox(height: 12),
                            LinearProgressIndicator(
                              value: next.fraction,
                              semanticsLabel:
                                  'Progression vers ${next.badge.title} : ${next.current} sur ${next.target}',
                            ),
                          ],
                        ),
                      )
                    else
                      const AppCard(
                        child: Text(
                          'Tous les objectifs de progression sont atteints.',
                        ),
                      ),
                    const SizedBox(height: 16),
                    _chemistry(context, ref),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    'HISTORIQUE${ownHistory == null ? '' : ' (${ownHistory.length})'}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  if (history.isLoading)
                    const AppCard(child: Text('Historique en chargement…'))
                  else if (history.hasError || corruptHistory)
                    _error(
                      'Historique indisponible.',
                      'Réessayer l’historique',
                      () {
                        ref
                          ..invalidate(playerMatchHistoryProvider(playerId))
                          ..invalidate(playerChemistryProvider(playerId));
                      },
                    )
                  else if (ownHistory != null && ownHistory.isEmpty)
                    const AppCard(child: Text('Aucun match joué'))
                  else if (ownHistory != null)
                    ...ownHistory.map((m) => _match(context, ref, player, m)),
                  const SizedBox(height: 16),
                  if (writable)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () =>
                              unawaited(_edit(context, ref, player)),
                          icon: const Icon(Remix.pencil_line),
                          label: const Text('Éditer'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          key: Key(
                            canDelete ? 'profile_delete' : 'profile_archive',
                          ),
                          style: canDelete
                              ? OutlinedButton.styleFrom(
                                  foregroundColor: context.colors.danger,
                                  side: BorderSide(
                                    color: context.colors.danger,
                                  ),
                                )
                              : null,
                          onPressed: () => unawaited(
                            _confirm(context, ref, player, delete: canDelete),
                          ),
                          icon: Icon(
                            canDelete
                                ? Remix.delete_bin_line
                                : player.isActive
                                ? Remix.archive_drawer_line
                                : Remix.check_line,
                          ),
                          label: Text(
                            canDelete
                                ? 'Supprimer'
                                : player.isActive
                                ? 'Archiver'
                                : 'Activer',
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          canDelete
                              ? 'La suppression nécessite une confirmation.'
                              : 'L’archivage conserve l’historique et les statistiques.',
                        ),
                      ],
                    ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  AppBar _bar(BuildContext context, List<Widget> actions) {
    final style =
        Theme.of(context).appBarTheme.titleTextStyle ??
        Theme.of(context).textTheme.titleLarge!;
    final painter =
        TextPainter(
          text: TextSpan(text: 'Profil joueur', style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(
          maxWidth: math.max<double>(
            1,
            MediaQuery.sizeOf(context).width - 88 - actions.length * 48,
          ),
        );
    final height = math.max<double>(56, painter.height + 16);
    painter.dispose();
    return AppBar(
      toolbarHeight: height,
      leading: IconButton(
        tooltip: 'Retour',
        icon: const Icon(Remix.arrow_left_s_line),
        onPressed: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/joueurs');
          }
        },
      ),
      title: DefaultTextStyle(
        style: style,
        overflow: TextOverflow.visible,
        child: const Text('Profil joueur'),
      ),
      actions: actions,
    );
  }

  Widget _header(BuildContext context, Player p, PlayerDetailStats? stats) {
    final name = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          p.name,
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(height: 1.5, fontWeight: FontWeight.bold),
        ),
        if (p.nickname?.isNotEmpty ?? false) Text('« ${p.nickname} »'),
        if (!p.isActive)
          Text(
            'Archivé',
            style: TextStyle(color: context.colors.foreground400),
          ),
      ],
    );
    final avatar = PlayerAvatar(
      scaleInitialWithText: true,
      source: p.avatarUrl,
      initial: p.name.isEmpty ? '?' : p.name[0].toUpperCase(),
      baseColor: context.colors.primary500,
      size: 76,
    );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (MediaQuery.sizeOf(context).width < 360 ||
              MediaQuery.textScalerOf(context).scale(16) > 22) ...[
            avatar,
            const SizedBox(height: 12),
            name,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                avatar,
                const SizedBox(width: 16),
                Expanded(child: name),
              ],
            ),
          if (stats != null) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 16,
              runSpacing: 8,
              children: [
                Text('J ${stats.matchesPlayed}'),
                Text('${stats.points} pts'),
                Text('${stats.goals} buts'),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _synthesis(BuildContext context, PlayerDetailStats s) => AppCard(
    key: const Key('profile_synthesis'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Synthèse et efficacité',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 16,
          runSpacing: 16,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 88,
              height: 88,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 76,
                    height: 76,
                    child: ExcludeSemantics(
                      child: CircularProgressIndicator(
                        value: s.matchesPlayed == 0
                            ? 0
                            : s.winRate.clamp(0.0, 1.0),
                        backgroundColor: context.colors.background700,
                        strokeWidth: 6,
                      ),
                    ),
                  ),
                  Semantics(
                    label: 'Taux de victoire en séances classées',
                    child: Text(
                      s.matchesPlayed == 0
                          ? '—'
                          : '${(s.winRate * 100).round()} %',
                    ),
                  ),
                ],
              ),
            ),
            Text('${s.wins} V · ${s.draws} N · ${s.losses} D'),
          ],
        ),
        const SizedBox(height: 16),
        ResponsiveGrid(
          children: [
            _metric(context, 'Séances classées', '${s.matchesPlayed}'),
            _metric(context, 'Points', '${s.points}'),
            _metric(
              context,
              'Points / séance classée',
              s.matchesPlayed == 0
                  ? '—'
                  : s.pointsPerMatch.toStringAsFixed(2).replaceAll('.', ','),
            ),
            _metric(context, 'Apparitions', '${s.appearances}'),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'STATISTIQUES BRUTES',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 12),
        ResponsiveGrid(
          children: [
            _metric(context, 'Buts', '${s.goals}'),
            _metric(context, 'Passes', '${s.assists}'),
            _metric(context, 'Jaunes', '${s.yellowCards}'),
            _metric(context, 'Rouges', '${s.redCards}'),
          ],
        ),
      ],
    ),
  );
  Widget _metric(BuildContext context, String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(height: 1.5, color: context.colors.foreground400),
      ),
      Text(
        value,
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(height: 1.5, fontWeight: FontWeight.bold),
      ),
    ],
  );
  Widget _error(String message, String label, VoidCallback retry) =>
      AppErrorState(message: message, retryLabel: label, onRetry: retry);
  Widget _chemistry(BuildContext context, WidgetRef ref) {
    final source = ref.watch(playerChemistryProvider(playerId));
    if (source.isLoading) {
      return const AppCard(child: Text('Affinités en chargement…'));
    }
    if (source.hasError) {
      return _error(
        'Affinités indisponibles.',
        'Réessayer les affinités',
        () => ref.invalidate(playerChemistryProvider(playerId)),
      );
    }
    final value = source.value;
    return value == null || value.isEmpty
        ? const SizedBox.shrink()
        : PlayerChemistryCard(chemistry: value);
  }

  Widget _match(
    BuildContext context,
    WidgetRef ref,
    Player player,
    PlayerMatchHistoryItem item,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: AppCard(
      padding: const EdgeInsets.all(12),
      child: TextButton(
        key: Key('profile_session_${item.sessionId}'),
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
        onPressed: () {
          if (_owns(context, ref, player)) {
            unawaited(context.push('/seances/${item.sessionId}'));
          }
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.formattedDate),
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [Text(item.scoreText), Text(item.outcomeText)],
            ),
            Text('${item.goals} buts · ${item.assists} passes'),
            if (item.yellowCards > 0 || item.redCards > 0)
              Text('${item.yellowCards} jaunes · ${item.redCards} rouges'),
          ],
        ),
      ),
    ),
  );
  Future<void> _edit(BuildContext context, WidgetRef ref, Player player) async {
    if (!_manage(context, ref, player)) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Consumer(
        builder: (ctx, local, _) {
          final group = local.watch(activeTeamIdProvider);
          final writable = local.watch(canWriteProvider('members'));
          if (group != player.teamId || !writable) {
            return const SafeArea(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Le groupe ou vos droits ont changé. Rouvrez ce formulaire.',
                ),
              ),
            );
          }
          return EditPlayerBottomSheet(player: player);
        },
      ),
    );
  }

  Future<void> _confirm(
    BuildContext context,
    WidgetRef ref,
    Player player, {
    required bool delete,
  }) async {
    if (!_manage(context, ref, player)) return;
    final verb = delete
        ? 'Supprimer'
        : player.isActive
        ? 'Archiver'
        : 'Activer';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (ctx, local, _) {
          final group = local.watch(activeTeamIdProvider);
          final allowed = local.watch(canWriteProvider('members'));
          if (group != player.teamId || !allowed) {
            return AlertDialog(
              content: const Text('Le groupe ou vos droits ont changé.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Fermer'),
                ),
              ],
            );
          }
          return AlertDialog(
            title: Text('$verb le joueur ?'),
            content: Text(
              delete
                  ? 'Sa suppression sera définitive.'
                  : 'Son historique et ses statistiques sont conservés.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Annuler'),
              ),
              ElevatedButton(
                onPressed: () {
                  if (_manage(context, ref, player)) {
                    Navigator.of(ctx).pop(true);
                  }
                },
                style: delete
                    ? ElevatedButton.styleFrom(
                        backgroundColor: context.colors.danger,
                        foregroundColor: Theme.of(ctx).colorScheme.onError,
                      )
                    : null,
                child: Text(verb),
              ),
            ],
          );
        },
      ),
    );
    if (!context.mounted ||
        confirmed != true ||
        !_manage(context, ref, player)) {
      return;
    }
    try {
      if (delete) {
        final check = ref.read(canDeletePlayerProvider(playerId));
        if (check.isLoading || check.hasError || check.value != true) return;
        final removed = await ref
            .read(playersListProvider.notifier)
            .removePlayer(player.id);
        if (!context.mounted || !_owns(context, ref, player)) return;
        if (!removed) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Impossible de supprimer ce joueur.')),
          );
          return;
        }
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/joueurs');
        }
      } else {
        await ref
            .read(playersListProvider.notifier)
            .togglePlayerActive(id: player.id, isActive: !player.isActive);
      }
    } on Object catch (_) {
      if (context.mounted && _owns(context, ref, player)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              delete
                  ? 'Impossible de supprimer ce joueur.'
                  : 'Impossible de modifier ce joueur. Réessayez.',
            ),
          ),
        );
      }
    }
  }
}
