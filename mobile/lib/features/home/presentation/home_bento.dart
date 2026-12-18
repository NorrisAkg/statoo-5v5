import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/responsive_grid.dart';
import '../../finance/application/finance_providers.dart';
import '../../players/application/players_provider.dart';
import '../../sessions/application/sessions_provider.dart';
import '../../shared/application/shared_providers.dart';
import '../../shared/domain/account_roles.dart';
import '../../shared/domain/sync_status.dart';
import '../../team/application/team_provider.dart';

/// Read-only projections of the same sources used by the destination screens.
class HomeBento extends ConsumerWidget {
  const HomeBento({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(activeTeamIdProvider);
    final service = ref.watch(sharedServiceProvider);
    final sync = ref.watch(sharedSyncStatusProvider(group));
    final players = ref.watch(playersListProvider);
    final sessions = ref.watch(allSessionsProvider);
    final report = group == null ? null : ref.watch(financialReportProvider);
    final roster = !players.isLoading && !players.hasError
        ? players.value?.where((p) => p.teamId == group).toList()
        : null;
    final active = roster?.where((p) => p.isActive).toList();
    final noGroup = group == null;
    Widget status(bool loading, String source, VoidCallback retry) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(loading ? 'Chargement…' : '—'),
        if (!loading)
          TextButton(
            key: Key('home_bento_${source}_retry'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: retry,
            child: const Text('Réessayer'),
          ),
      ],
    );
    const select = Text('Sélectionner un groupe');
    final currentIdentity =
        group != null && service.groupId == group && service.identityValid;
    final sharedAccount =
        (service.identity?['account'] as Map?)?['shared'] == true;
    final roles = service.roles
        .map((r) => roleLabels[r])
        .whereType<String>()
        .toSet();
    final syncLabel = switch (sync) {
      SyncStatus.local => 'Local',
      SyncStatus.reconnect => 'À reconnecter',
      SyncStatus.unverified => 'À actualiser',
      SyncStatus.syncing => 'Synchronisation…',
      SyncStatus.pending => 'En attente',
      SyncStatus.review => 'À vérifier',
      SyncStatus.retry => 'À réessayer',
      SyncStatus.upToDate => 'À jour',
    };
    return ResponsiveGrid(
      minItemWidth: 132,
      children: [
        _BentoTile(
          name: 'players',
          title: 'Effectif',
          icon: Remix.team_line,
          onTap: noGroup ? null : () => context.go('/joueurs'),
          child: noGroup
              ? select
              : active == null
              ? status(
                  players.isLoading,
                  'players',
                  () => ref.invalidate(playersListProvider),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Value('${active.length}'),
                    const Text('Joueurs actifs'),
                    if (active.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: [
                            for (final player in active.take(3))
                              InitialAvatar(
                                initial: player.name.isEmpty
                                    ? ' ?'
                                    : player.name.characters.first,
                                baseColor: InitialAvatar.colorForName(
                                  player.name,
                                ),
                                size: 28,
                                scaleWithText: true,
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        _BentoTile(
          name: 'sessions',
          title: 'Séances',
          icon: Remix.calendar_event_line,
          onTap: noGroup ? null : () => context.go('/seances'),
          child: noGroup
              ? select
              : sessions.isLoading ||
                    sessions.hasError ||
                    sessions.value == null
              ? status(
                  sessions.isLoading,
                  'sessions',
                  () => ref.invalidate(allSessionsProvider),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Value(
                      '${sessions.value!.where((s) => s.isClosed).length}',
                    ),
                    const Text('Séances clôturées'),
                  ],
                ),
        ),
        _BentoTile(
          name: 'finances',
          title: 'Caisse',
          icon: Remix.wallet_3_line,
          onTap: noGroup ? null : () => context.push('/finances'),
          child: noGroup
              ? select
              : report!.isLoading || report.hasError || report.value == null
              ? status(report.isLoading, 'finances', () {
                  ref
                    ..invalidate(financialPointsProvider)
                    ..invalidate(financialReportProvider);
                })
              : Builder(
                  builder: (context) {
                    final data = report.value!;
                    final debtors = roster
                        ?.where(
                          (p) => (data.members[p.id]?.amountToSettle ?? 0) > 0,
                        )
                        .length;
                    final amount = NumberFormat.decimalPattern('fr_FR')
                        .format(data.cash)
                        .replaceAll(RegExp('[\u00a0\u202f]'), ' ');
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$amount F',
                          key: const Key('home_bento_cash'),
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: context.colors.primary400,
                          ),
                        ),
                        if (debtors == null)
                          status(
                            players.isLoading,
                            'finance_roster',
                            () => ref.invalidate(playersListProvider),
                          )
                        else
                          Text(
                            !data.isComplete && debtors == 0
                                ? 'Soldes à compléter'
                                : '$debtors à régulariser',
                          ),
                        if (!data.isComplete)
                          Text(
                            'Provisoire · ${data.pendingPeriods.length} point${data.pendingPeriods.length == 1 ? '' : 's'} à compléter',
                          ),
                        Text(
                          'Au ${DateFormat('dd/MM/yyyy', 'fr_FR').format(data.asOf)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          service.canWrite(group, 'finance')
                              ? 'Gérer les finances'
                              : 'Consulter les finances',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    );
                  },
                ),
        ),
        _BentoTile(
          name: 'shared',
          title: 'Partage',
          icon: Remix.cloud_line,
          onTap: noGroup ? null : () => context.push('/groupe-partage'),
          child: noGroup
              ? select
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (currentIdentity) ...[
                      Text(
                        group,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (sharedAccount)
                        const Text('Lecture seule')
                      else if (roles.isEmpty)
                        const Text('Rôle non disponible')
                      else
                        for (final role in roles) Text(role),
                      TextButton.icon(
                        key: const Key('home_bento_copy_id'),
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: () async {
                          if (ref.read(activeTeamIdProvider) != group ||
                              service.groupId != group ||
                              !service.identityValid) {
                            return;
                          }
                          var message = 'Identifiant copié';
                          try {
                            await Clipboard.setData(ClipboardData(text: group));
                          } on PlatformException {
                            message = 'Copie impossible. Réessayez.';
                          }
                          if (context.mounted &&
                              ref.read(activeTeamIdProvider) == group) {
                            ScaffoldMessenger.of(context)
                                .showSnackBar(SnackBar(content: Text(message)));
                          }
                        },
                        icon: const Icon(Remix.file_copy_line, size: 18),
                        label: const Text('Copier'),
                      ),
                    ] else
                      Text(
                        sync == SyncStatus.reconnect
                            ? 'Connexion requise'
                            : 'Groupe local',
                      ),
                    Text(
                      'Synchronisation : $syncLabel',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _Value extends StatelessWidget {
  const _Value(this.value);
  final String value;
  @override
  Widget build(BuildContext context) => Text(
    value,
    style: TextStyle(
      fontSize: 28,
      fontWeight: FontWeight.w700,
      color: context.colors.foreground50,
    ),
  );
}

class _BentoTile extends StatelessWidget {
  const _BentoTile({
    required this.name,
    required this.title,
    required this.icon,
    required this.child,
    this.onTap,
  });
  final String name;
  final String title;
  final IconData icon;
  final Widget child;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => AppCard(
    key: Key('home_bento_${name}_tile'),
    padding: EdgeInsets.zero,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 190),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, color: context.colors.primary400, size: 20),
                  Icon(
                    Remix.arrow_right_s_line,
                    color: context.colors.foreground400,
                    size: 18,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              child,
            ],
          ),
        ),
      ),
    ),
  );
}
