import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/primary_button.dart';
import '../../shared/application/shared_providers.dart';
import '../../shared/domain/account_roles.dart';
import '../../shared/domain/sync_status.dart';
import '../application/team_provider.dart';
import '../domain/team_info.dart';

Future<void> showTeamSwitcher(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      backgroundColor: Colors.transparent,
      builder: (context) => const TeamSwitcherBottomSheet(),
    );

class TeamSwitcherBottomSheet extends ConsumerStatefulWidget {
  const TeamSwitcherBottomSheet({super.key});

  @override
  ConsumerState<TeamSwitcherBottomSheet> createState() => _TeamSwitcherState();
}

class _TeamSwitcherState extends ConsumerState<TeamSwitcherBottomSheet> {
  String? _target;
  String? _error;
  bool _decided = false;

  void _close() {
    if (_decided || _target != null) return;
    _decided = true;
    Navigator.of(context).pop();
  }

  void _navigate(String path) {
    if (_decided || _target != null) return;
    _decided = true;
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    unawaited(router.push(path));
  }

  Future<void> _switch(TeamInfo team, bool isActive) async {
    if (_decided || _target != null) return;
    if (isActive) {
      _close();
      return;
    }
    setState(() {
      _target = team.id;
      _error = null;
    });
    try {
      await ref.read(teamInfoProvider.notifier).switchTeam(team.id);
      if (!mounted || _decided || ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      if (ref.read(activeTeamIdProvider) != team.id) {
        throw StateError('La sélection a changé.');
      }
      _decided = true;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger.showSnackBar(
        SnackBar(content: Text('Groupe actif : ${team.displayName}')),
      );
    } on Object {
      if (mounted && !_decided) {
        setState(() => _error = 'Impossible de changer de groupe. Réessayez.');
      }
    } finally {
      if (mounted) setState(() => _target = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(allTeamsProvider);
    final activeId =
        ref.watch(activeTeamIdProvider) ??
        ref.watch(activeTeamProvider).value?.id;
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final busy = _target != null;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 640,
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: colors.background900,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: colors.background700),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.background700,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'Vos groupes',
                            style: theme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              height: 1.5,
                            ),
                          ),
                          if (all.hasValue && !all.isLoading && !all.hasError)
                            Text(
                              '${all.value!.length} ${all.value!.length == 1 ? 'groupe' : 'groupes'}',
                              style: theme.bodyMedium?.copyWith(
                                color: colors.foreground400,
                                height: 1.5,
                              ),
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Fermer',
                      onPressed: busy ? null : _close,
                      icon: const Icon(Remix.close_line),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Basculez entre vos groupes, créez-en un ou rejoignez un groupe partagé.',
                  style: theme.bodyMedium?.copyWith(
                    color: colors.foreground400,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                if (busy) ...[
                  Semantics(
                    liveRegion: true,
                    child: const Text('Changement de groupe…'),
                  ),
                  const SizedBox(height: 8),
                  const LinearProgressIndicator(),
                  const SizedBox(height: 16),
                ],
                if (_error != null) ...[
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      _error!,
                      style: theme.bodyMedium?.copyWith(
                        color: colors.danger,
                        height: 1.5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                all.when(
                  skipLoadingOnRefresh: false,
                  data: (teams) => teams.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Text('Aucun groupe configuré'),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final team in teams)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _TeamTile(
                                  team: team,
                                  isActive: team.id == activeId,
                                  onTap: busy
                                      ? null
                                      : () => unawaited(
                                          _switch(team, team.id == activeId),
                                        ),
                                ),
                              ),
                          ],
                        ),
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, _) => AppErrorState(
                    message: 'Impossible de charger vos groupes.',
                    onRetry: () => ref.invalidate(allTeamsProvider),
                  ),
                ),
                const SizedBox(height: 12),
                PrimaryButton(
                  label: 'Créer un nouveau groupe',
                  icon: Remix.add_line,
                  onPressed: busy ? null : () => _navigate('/creer-equipe'),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 52),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    textStyle: theme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                    ),
                  ),
                  icon: const Icon(Remix.group_line),
                  label: const Text(
                    'Rejoindre un groupe',
                    textAlign: TextAlign.center,
                  ),
                  onPressed: busy
                      ? null
                      : () => _navigate('/groupe-partage?rejoindre=1'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TeamTile extends ConsumerWidget {
  const _TeamTile({
    required this.team,
    required this.isActive,
    required this.onTap,
  });
  final TeamInfo team;
  final bool isActive;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(sharedStatusProvider);
    final service = ref.watch(sharedServiceProvider);
    final status = ref.watch(sharedSyncStatusProvider(team.id));
    final shared =
        service.protectedGroups.contains(team.id) || service.groupId == team.id;
    final connected =
        service.groupId == team.id &&
        service.identityValid &&
        status != SyncStatus.reconnect;
    final collective =
        (service.identity?['account'] as Map?)?['shared'] == true;
    final roles = service.roles
        .where(roleLabels.containsKey)
        .map((r) => roleLabels[r]!)
        .toSet();
    final statusLabel = switch (status) {
      SyncStatus.local => 'Local',
      SyncStatus.reconnect => 'À reconnecter',
      SyncStatus.unverified => 'À actualiser',
      SyncStatus.syncing => 'Synchronisation…',
      SyncStatus.pending => 'En attente',
      SyncStatus.review => 'À vérifier',
      SyncStatus.retry => 'À réessayer',
      SyncStatus.upToDate => 'À jour',
    };
    final colors = context.colors;
    final theme = Theme.of(context).textTheme;
    final counts = ref.watch(teamCountsProvider(team.id));
    final detail = theme.bodyMedium?.copyWith(
      color: colors.foreground400,
      height: 1.5,
    );
    return Semantics(
      selected: isActive,
      button: true,
      child: Material(
        color: isActive
            ? colors.primary500.withValues(alpha: 0.1)
            : colors.background800,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: isActive ? colors.primary500 : colors.background700,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('team-card-${team.id}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Icon(
                      shared ? Remix.shield_line : Remix.smartphone_line,
                      color: colors.primary500,
                      size: 28,
                    ),
                    Text(
                      team.displayName,
                      style: theme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.5,
                      ),
                    ),
                    if (isActive)
                      Text(
                        'Actif',
                        style: theme.labelLarge?.copyWith(
                          color: colors.primary400,
                          fontWeight: FontWeight.w700,
                          height: 1.5,
                        ),
                      ),
                  ],
                ),
                if (team.displayName != team.name) ...[
                  const SizedBox(height: 8),
                  Text(team.name, style: detail),
                ],
                const SizedBox(height: 8),
                if (shared)
                  Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      Text(
                        '#${team.id}',
                        style: detail?.copyWith(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        statusLabel,
                        style: detail?.copyWith(
                          color: status == SyncStatus.upToDate
                              ? colors.primary500
                              : colors.foreground400,
                        ),
                      ),
                      if (!connected)
                        Text('Rôle à vérifier', style: detail)
                      else if (collective)
                        Text('Accès collectif · Lecture seule', style: detail)
                      else if (roles.isEmpty)
                        Text('Rôle non renseigné', style: detail)
                      else
                        for (final role in roles) Text(role, style: detail),
                    ],
                  )
                else
                  Text('Local sur cet appareil', style: detail),
                const SizedBox(height: 8),
                Text(
                  [
                    team.format,
                    if (team.location?.trim().isNotEmpty ?? false)
                      team.location!.trim(),
                  ].join(' · '),
                  style: detail,
                ),
                const SizedBox(height: 4),
                counts.when(
                  skipLoadingOnRefresh: false,
                  data: (values) {
                    final players = values['players'];
                    final sessions = values['sessions'];
                    if (players == null ||
                        sessions == null ||
                        players < 0 ||
                        sessions < 0) {
                      return Text('Effectif indisponible', style: detail);
                    }
                    return Text(
                      '$players ${players <= 1 ? 'joueur' : 'joueurs'} · $sessions ${sessions <= 1 ? 'séance' : 'séances'}',
                      style: detail,
                    );
                  },
                  loading: () =>
                      Text('Chargement de l’effectif…', style: detail),
                  error: (_, _) => Text('Effectif indisponible', style: detail),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
