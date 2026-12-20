import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/player_sort.dart';
import '../../../core/widgets/app_bar_subtitle.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/labeled_field.dart';
import '../../../core/widgets/player_avatar.dart';
import '../../ranking/application/ranking_providers.dart';
import '../../ranking/domain/standing_entry.dart';
import '../../shared/application/shared_providers.dart';
import '../../team/application/team_provider.dart';
import '../../team/presentation/team_switcher_bottom_sheet.dart';
import '../application/players_provider.dart';
import '../domain/player.dart';
import 'edit_player_bottom_sheet.dart';
import 'new_player_bottom_sheet.dart';

class PlayersScreen extends ConsumerWidget {
  const PlayersScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(activeTeamProvider); // Hydrate the active group on a cold entry.
    final group = ref.watch(activeTeamIdProvider);
    if (group == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Effectif')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Sélectionnez un groupe pour consulter l’effectif.'),
          ),
        ),
      );
    }
    return _PlayersGroupScreen(key: ValueKey(group), group: group);
  }
}

class _PlayersGroupScreen extends ConsumerStatefulWidget {
  const _PlayersGroupScreen({required this.group, super.key});
  final String group;
  @override
  ConsumerState<_PlayersGroupScreen> createState() => _PlayersGroupState();
}

class _PlayersGroupState extends ConsumerState<_PlayersGroupScreen> {
  final _searchController = TextEditingController();
  bool _archived = false;
  @override
  void initState() {
    super.initState();
    _searchController.addListener(_searchChanged);
  }

  void _searchChanged() => setState(() {});
  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool _owns() => mounted && ref.read(activeTeamIdProvider) == widget.group;
  bool _manage(Player? p) =>
      _owns() &&
      (p == null || p.teamId == widget.group) &&
      ref.read(canWriteProvider('members')) &&
      ref.read(sharedServiceProvider).canWrite(widget.group, 'members');
  bool _deletable(Player p) {
    if (!_manage(p)) return false;
    final data = ref.read(deletablePlayerIdsProvider);
    return !data.isLoading &&
        !data.hasError &&
        (data.value?.contains(p.id) ?? false);
  }

  void _message(String message) {
    if (_owns()) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final source = ref.watch(playersListProvider);
    final team = ref.watch(activeTeamProvider);
    final writable = ref.watch(canWriteProvider('members'));
    final deletable = ref.watch(deletablePlayerIdsProvider);
    final standings = ref.watch(standingsProvider);
    final rows = source.isLoading || source.hasError
        ? null
        : source.value?.where((p) => p.teamId == widget.group).toList();
    final active = rows?.where((p) => p.isActive).length;
    final archived = rows?.where((p) => !p.isActive).length;
    final query = _searchController.text.trim().toLowerCase();
    final selected =
        (rows ?? [])
            .where((p) => p.isActive != _archived)
            .where(
              (p) =>
                  p.name.toLowerCase().contains(query) ||
                  (p.nickname?.toLowerCase().contains(query) ?? false),
            )
            .toList()
          ..sort(comparePlayersAlphabetically);
    final scores = standings.isLoading || standings.hasError
        ? <String, StandingEntry>{}
        : {for (final s in standings.value ?? <StandingEntry>[]) s.playerId: s};
    final subtitle = active == null
        ? (source.hasError
              ? 'Effectif indisponible'
              : 'Chargement de l’effectif…')
        : '$active actifs${!team.isLoading && team.value?.id == widget.group ? ' · ${team.value!.name}' : ''}';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Effectif'),
        actions: [
          IconButton(
            tooltip: 'Changer de groupe',
            icon: const Icon(Remix.arrow_left_right_line),
            onPressed: () => showTeamSwitcher(context),
          ),
        ],
        bottom: buildAppBarSubtitle(context, subtitle),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: ListView(
            key: const Key('roster_list'),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final stacked =
                      MediaQuery.textScalerOf(context).scale(14) > 19;
                  final buttons = [
                    _tab('Actifs (${active ?? '—'})', false),
                    _tab('Archivés (${archived ?? '—'})', true),
                  ];
                  return stacked
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            buttons.first,
                            const SizedBox(height: 8),
                            buttons.last,
                          ],
                        )
                      : Row(
                          children: [
                            Expanded(child: buttons.first),
                            const SizedBox(width: 8),
                            Expanded(child: buttons.last),
                          ],
                        );
                },
              ),
              const SizedBox(height: 16),
              LabeledField(
                label: 'Rechercher un joueur',
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Nom ou surnom',
                    prefixIcon: MediaQuery.textScalerOf(context).scale(16) > 22
                        ? null
                        : const Icon(Remix.search_line),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Effacer la recherche',
                            icon: const Icon(Remix.close_circle_fill),
                            onPressed: _searchController.clear,
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (source.isLoading)
                const Center(child: CircularProgressIndicator())
              else if (source.hasError)
                AppErrorState(
                  message: 'Impossible de charger les joueurs.',
                  onRetry: () => ref.invalidate(playersListProvider),
                )
              else if (selected.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Column(
                    children: [
                      Text(
                        query.isNotEmpty
                            ? 'Aucun résultat pour « ${_searchController.text.trim()} »'
                            : rows!.isEmpty
                            ? 'Aucun joueur dans ce groupe'
                            : _archived
                            ? 'Aucun joueur archivé'
                            : 'Aucun joueur actif',
                      ),
                      if (query.isNotEmpty)
                        TextButton(
                          onPressed: _searchController.clear,
                          child: const Text('Effacer la recherche'),
                        ),
                    ],
                  ),
                )
              else
                ...selected.map(
                  (p) => _card(
                    p,
                    scores[p.id],
                    writable &&
                        !deletable.isLoading &&
                        !deletable.hasError &&
                        (deletable.value?.contains(p.id) ?? false),
                    statsKnown: !standings.isLoading && !standings.hasError,
                  ),
                ),
            ],
          ),
        ),
      ),
      floatingActionButton: writable
          ? FloatingActionButton(
              tooltip: 'Ajouter un joueur',
              onPressed: () => unawaited(_edit(null)),
              backgroundColor: context.colors.primary500,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              child: const Icon(Remix.add_line),
            )
          : null,
    );
  }

  Widget _tab(String label, bool archived) => Semantics(
    key: Key(archived ? 'roster_archived' : 'roster_active'),
    selected: _archived == archived,
    child: OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        backgroundColor: _archived == archived
            ? context.colors.primary500
            : null,
        foregroundColor: _archived == archived
            ? Theme.of(context).colorScheme.onPrimary
            : context.colors.foreground300,
      ),
      onPressed: () => setState(() => _archived = archived),
      child: Text(label),
    ),
  );
  Widget _card(
    Player p,
    StandingEntry? score,
    bool deletable, {
    required bool statsKnown,
  }) {
    final writable = ref.watch(canWriteProvider('members'));
    final name = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          p.name,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            height: 1.5,
          ),
        ),
        if (p.nickname?.isNotEmpty ?? false)
          Text(
            p.nickname!,
            style: TextStyle(
              color: context.colors.foreground400,
              fontSize: 14,
              height: 1.5,
            ),
          ),
      ],
    );
    final avatar = PlayerAvatar(
      scaleInitialWithText: true,
      source: p.avatarUrl,
      initial: p.name.isEmpty ? '?' : p.name[0].toUpperCase(),
      baseColor: InitialAvatar.colorForName(p.name),
      size: 48,
    );
    final actions = <Widget>[
      if (deletable)
        IconButton(
          tooltip: 'Supprimer ce joueur',
          icon: Icon(Remix.delete_bin_line, color: context.colors.danger),
          onPressed: () => unawaited(_delete(p)),
        ),
      if (writable)
        IconButton(
          tooltip: 'Gérer ${p.name}',
          icon: const Icon(Remix.more_2_fill),
          onPressed: () => unawaited(_options(p)),
        ),
    ];
    final card = Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: context.colors.background900,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: context.colors.background700),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            if (_owns()) unawaited(context.push('/joueurs/${p.id}'));
          },
          onLongPress: writable ? () => unawaited(_options(p)) : null,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (MediaQuery.textScalerOf(context).scale(16) > 22) ...[
                  avatar,
                  const SizedBox(height: 8),
                  name,
                  if (actions.isNotEmpty) Wrap(children: actions),
                ] else
                  Row(
                    children: [
                      avatar,
                      const SizedBox(width: 16),
                      Expanded(child: name),
                      ...actions,
                    ],
                  ),
                const SizedBox(height: 8),
                Text(
                  !statsKnown
                      ? 'Statistiques indisponibles'
                      : score != null && score.matchesPlayed > 0
                      ? 'J ${score.matchesPlayed} · ${score.points} pts'
                      : 'Aucune séance classée',
                  style: TextStyle(
                    color: context.colors.foreground400,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                if (!p.isActive)
                  Text(
                    'Archivé',
                    style: TextStyle(color: context.colors.foreground400),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    return deletable
        ? Dismissible(
            key: ValueKey('dismiss_player_${p.id}'),
            direction: DismissDirection.endToStart,
            background: Container(
              color: context.colors.danger,
              alignment: Alignment.centerRight,
              child: const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Supprimer'),
              ),
            ),
            confirmDismiss: (_) => _delete(p),
            child: card,
          )
        : card;
  }

  Future<void> _edit(Player? player) async {
    if (!_manage(player)) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Consumer(
        builder: (ctx, local, _) {
          final group = local.watch(activeTeamIdProvider);
          final allowed = local.watch(canWriteProvider('members'));
          if (!mounted || group != widget.group || !allowed) {
            return const SafeArea(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Le groupe ou vos droits ont changé. Rouvrez ce formulaire.',
                ),
              ),
            );
          }
          return player == null
              ? const NewPlayerBottomSheet()
              : EditPlayerBottomSheet(player: player);
        },
      ),
    );
  }

  Future<bool> _delete(Player player) async {
    if (!_deletable(player)) return false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Supprimer ${player.name} ?'),
        content: const Text(
          'Ce joueur n’a participé à aucune séance. Sa suppression sera définitive.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: context.colors.danger,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !_deletable(player)) return false;
    try {
      final removed = await ref
          .read(playersListProvider.notifier)
          .removePlayer(player.id);
      if (!removed) _message('Impossible de supprimer ce joueur.');
      return removed;
    } on Object catch (_) {
      _message('Impossible de supprimer ce joueur.');
      return false;
    }
  }

  Future<void> _options(Player player) async {
    if (!_manage(player)) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Consumer(
        builder: (ctx, local, _) {
          final group = local.watch(activeTeamIdProvider);
          final allowed = local.watch(canWriteProvider('members'));
          if (!mounted || group != widget.group || !allowed) {
            return const SafeArea(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Le groupe ou vos droits ont changé.'),
              ),
            );
          }
          return SafeArea(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      player.name,
                      style: Theme.of(ctx).textTheme.titleMedium,
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        unawaited(_edit(player));
                      },
                      child: const Text('Modifier le joueur'),
                    ),
                    if (_deletable(player))
                      TextButton(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          unawaited(_delete(player));
                        },
                        child: const Text('Supprimer définitivement'),
                      )
                    else
                      TextButton(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          unawaited(_toggle(player));
                        },
                        child: Text(
                          player.isActive
                              ? 'Archiver le joueur'
                              : 'Activer le joueur',
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _toggle(Player player) async {
    if (!_manage(player)) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          player.isActive ? 'Archiver le joueur ?' : 'Activer le joueur ?',
        ),
        content: const Text(
          'Son historique et ses statistiques sont conservés.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(player.isActive ? 'Archiver' : 'Activer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !_manage(player)) return;
    try {
      await ref
          .read(playersListProvider.notifier)
          .togglePlayerActive(id: player.id, isActive: !player.isActive);
    } on Object catch (_) {
      _message('Impossible de modifier ce joueur. Réessayez.');
    }
  }
}
