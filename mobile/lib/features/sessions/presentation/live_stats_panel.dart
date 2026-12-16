import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_row.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/soccer_shoe_icon.dart';
import '../../team/application/team_provider.dart';
import '../application/sessions_provider.dart';
import '../domain/participation.dart';
import '../domain/session.dart';
import '../domain/session_summary.dart';
import '../domain/team_appearance.dart';
import 'goal_attribution_sheet.dart';
import 'player_discipline_sheet.dart';
import 'session_team_colors.dart';
import 'team_tab_pill.dart';

/// Live entry shares the persisted aggregates used by home, finance and ranking.
class LiveStatsPanel extends ConsumerStatefulWidget {
  const LiveStatsPanel({
    required this.session,
    required this.players,
    required this.editable,
    super.key,
  });
  final Session session;
  final List<SessionParticipantDetail> players;
  final bool editable;
  @override
  ConsumerState<LiveStatsPanel> createState() => _LiveStatsPanelState();
}

class _LiveStatsPanelState extends ConsumerState<LiveStatsPanel> {
  Team selected = Team.a;
  bool busy = false;
  bool pickingGoal = false;
  String? message;
  bool get writable => widget.editable && !busy;
  String name(String? id) =>
      widget.players
          .where((p) => p.participation.id == id)
          .firstOrNull
          ?.playerName ??
      'Non attribué';

  /// Enregistre [action] (ou annule la dernière si `null`) et renvoie
  /// l'identifiant de l'entrée créée dans le journal.
  Future<String?> mutate(Map<String, dynamic>? action, {String? edit}) =>
      _write<String?>(
        (live) => live.recordLive(widget.session.id, action, edit: edit),
      );

  Future<T?> _write<T>(
    Future<T> Function(SessionsController controller) write,
  ) async {
    if (!writable) return null;
    setState(() => busy = true);
    try {
      final result = await write(ref.read(sessionsControllerProvider));
      if (mounted) setState(() => message = 'Enregistré sur cet appareil');
      return result;
    } on Object catch (e) {
      if (mounted) {
        setState(
          () => message = e is StateError
              ? e.message
              : 'Enregistrement impossible : $e',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
    return null;
  }

  /// Saisie d'un but (buteur puis passeur). Les cartons passent par
  /// [_openDisciplineSheet].
  Future<void> pickGoal({String? player, String? edit, Team? eventTeam}) async {
    if (!writable || pickingGoal) return;
    pickingGoal = true;
    final sessionId = widget.session.id;
    final group = ref.read(activeTeamIdProvider);
    final team = eventTeam ?? selected;
    final players = widget.players
        .where(
          (p) =>
              p.participation.team == team &&
              p.participation.sessionId == sessionId,
        )
        .toList();
    try {
      final action = await showGoalAttributionSheet(
        context: context,
        team: team,
        teamName: widget.session.teamName(team),
        teamColor: widget.session.teamColor(context, team),
        players: players,
        initialScorer: player,
        editing: edit != null,
      );
      if (action != null &&
          mounted &&
          writable &&
          widget.session.id == sessionId &&
          ref.read(activeTeamIdProvider) == group) {
        await mutate(action, edit: edit);
      }
    } finally {
      pickingGoal = false;
    }
  }

  Future<void> _openDisciplineSheet(SessionParticipantDetail p) async {
    if (!writable) return;
    final action = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (context) => PlayerDisciplineSheet(
        playerName: p.playerName,
        playerId: p.participation.id,
        team: p.participation.team,
        yellowCards: p.participation.yellowCards,
        redCards: p.participation.redCards,
      ),
    );
    if (action != null && mounted) {
      final entry = await mutate(action);
      if (entry != null && mounted) {
        final isYellow = action['type'] == 'yellow';
        final isDecrement = action['delta'] == -1;
        final cardName = isYellow ? 'Carton jaune' : 'Carton rouge';
        final verb = isDecrement ? 'retiré pour' : 'attribué à';
        final msg = '$cardName $verb ${p.playerName}';

        // Le SnackBar survit au panneau : contrôleur et messagerie sont
        // capturés maintenant pour que « Annuler » marche après un retour
        // ou pendant une autre écriture.
        final controller = ref.read(sessionsControllerProvider);
        final messenger = ScaffoldMessenger.of(context);
        final sessionId = widget.session.id;
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(msg),
              action: SnackBarAction(
                label: 'Annuler',
                // UX-001 : annule ce carton précis, pas la dernière action.
                onPressed: () =>
                    _revertCard(controller, messenger, sessionId, entry),
              ),
            ),
          );
      }
    }
  }

  Future<void> _revertCard(
    SessionsController controller,
    ScaffoldMessengerState messenger,
    String sessionId,
    String entry,
  ) async {
    String feedback;
    try {
      await controller.revertLive(sessionId, entry);
      feedback = 'Carton annulé';
    } on Object catch (e) {
      feedback = e is StateError ? e.message : 'Annulation impossible : $e';
    }
    if (mounted) setState(() => message = feedback);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(feedback)));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final isTournament = s.sessionType == SessionType.tournament3;
    final teams = [Team.a, Team.b, if (isTournament) Team.c];
    final activeSelected = (!isTournament && selected == Team.c)
        ? Team.a
        : selected;
    final players = widget.players
        .where((p) => p.participation.team == activeSelected)
        .toList();
    final journal = ref.watch(liveJournalProvider(s.id));
    final operations = journal.value ?? <Map<String, dynamic>>[];
    final events = <String, Map<String, dynamic>>{};
    for (final op in operations) {
      events[(op['target'] ?? op['id']) as String] = op;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdaptiveRow(
          children: [
            for (int i = 0; i < teams.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: TeamTabPill(
                  title: s.teamName(teams[i]),
                  playerCount: widget.players
                      .where((p) => p.participation.team == teams[i])
                      .length,
                  color: s.teamColor(context, teams[i]),
                  isSelected: activeSelected == teams[i],
                  onTap: () => setState(() => selected = teams[i]),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (widget.editable) ...[
          AdaptiveRow(
            children: [
              if (!isTournament)
                Expanded(
                  child: Tooltip(
                    message: 'Ajouter un but',
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                      ),
                      onPressed: writable ? pickGoal : null,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Remix.football_line,
                            size: 20,
                            color: context.colors.foreground50,
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Remix.add_line,
                            size: 16,
                            color: context.colors.foreground50,
                          ),
                          const SizedBox(width: 6),
                          const Flexible(
                            child: Text(
                              'Ajouter un but',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (!isTournament) const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                  ),
                  onPressed:
                      writable && operations.isNotEmpty && !journal.hasError
                      ? () => mutate(null)
                      : null,
                  child: const Text(
                    'Annuler la dernière action',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ],
        if (!isTournament && writable) ...[
          const SizedBox(height: 12),
          AdaptiveRow(
            children: [
              for (final team in const [Team.a, Team.b]) ...[
                if (team == Team.b) const SizedBox(width: 10),
                Expanded(
                  child: _TeamGoalTriggerButton(
                    key: Key('live_goal_trigger_${team.name}'),
                    teamName: widget.session.teamName(team),
                    teamColor: widget.session.teamColor(context, team),
                    onPressed: () => pickGoal(eventTeam: team),
                  ),
                ),
              ],
            ],
          ),
        ],
        if (busy) const LinearProgressIndicator(),
        if (message != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(message!, semanticsLabel: message),
          ),
        if (journal.hasError)
          Text(
            'Journal local indisponible : ${journal.error}. Les statistiques conservées restent affichées.',
          ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (players.isEmpty) const Text('Aucun joueur assigné'),
              for (final p in players)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: writable
                              ? () => _openDisciplineSheet(p)
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                InitialAvatar(
                                  initial: p.playerName.trim().isNotEmpty
                                      ? p.playerName.trim()[0]
                                      : '?',
                                  baseColor: InitialAvatar.colorForName(
                                    p.playerName,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        p.playerName,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Semantics(
                                        label:
                                            '${p.playerName}: ${p.participation.goals} buts, ${p.participation.assists} passes, ${p.participation.yellowCards} cartons jaunes, ${p.participation.redCards} cartons rouges',
                                        excludeSemantics: true,
                                        child: Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            _buildStatItem(
                                              icon: Icon(
                                                Remix.football_line,
                                                size: 13,
                                                color:
                                                    context.colors.primary400,
                                              ),
                                              count: p.participation.goals,
                                              color: context.colors.primary400,
                                            ),
                                            _buildStatItem(
                                              icon: SoccerShoeIcon(
                                                size: 13,
                                                color:
                                                    context.colors.secondary400,
                                              ),
                                              count: p.participation.assists,
                                              color:
                                                  context.colors.secondary400,
                                            ),
                                            _buildStatItem(
                                              icon: Container(
                                                width: 7,
                                                height: 10,
                                                decoration: BoxDecoration(
                                                  color: context.colors.card,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        1.5,
                                                      ),
                                                ),
                                              ),
                                              count:
                                                  p.participation.yellowCards,
                                              color: context.colors.card,
                                            ),
                                            _buildStatItem(
                                              icon: Container(
                                                width: 7,
                                                height: 10,
                                                decoration: BoxDecoration(
                                                  color: context.colors.danger,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        1.5,
                                                      ),
                                                ),
                                              ),
                                              count: p.participation.redCards,
                                              color: context.colors.danger,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (widget.editable)
                        IconButton(
                          tooltip: 'Ajouter un but pour ${p.playerName}',
                          onPressed: writable
                              ? () => pickGoal(player: p.participation.id)
                              : null,
                          icon: const Icon(Remix.add_line),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        if (events.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            'Dernières actions',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const Text('Historique de cet appareil'),
          for (final entry in events.entries.toList().reversed.take(8))
            Builder(
              builder: (context) {
                final a = entry.value['action'] as Map;
                final t = Team.values.firstWhere(
                  (t) => t.name.toUpperCase() == a['team'],
                );
                final type = a['type'];
                final isRemove = a['delta'] == -1;
                final label = type == 'goal'
                    ? 'But'
                    : type == 'win'
                    ? 'Victoire ${isRemove ? 'retirée' : 'ajoutée'}'
                    : type == 'yellow'
                    ? (isRemove ? 'Carton jaune retiré' : 'Carton jaune')
                    : (isRemove ? 'Carton rouge retiré' : 'Carton rouge');
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$label · ${s.teamName(t)}${type == 'win' ? '' : ' · ${name(a['player'] as String?)}'}',
                      ),
                      if (a['assist'] != null)
                        Text('Passe de ${name(a['assist'] as String?)}'),
                      if (widget.editable && type == 'goal')
                        TextButton(
                          onPressed: writable
                              ? () => pickGoal(
                                  edit: entry.key,
                                  eventTeam: t,
                                  player: a['player'] as String?,
                                )
                              : null,
                          child: const Text('Modifier ce but'),
                        ),
                    ],
                  ),
                );
              },
            ),
        ],
      ],
    );
  }

  Widget _buildStatItem({
    required Widget icon,
    required int count,
    required Color color,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        const SizedBox(width: 4),
        Text(
          '$count',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

class _TeamGoalTriggerButton extends StatelessWidget {
  const _TeamGoalTriggerButton({
    required this.teamName,
    required this.teamColor,
    required this.onPressed,
    super.key,
  });

  final String teamName;
  final Color teamColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: teamColor.withValues(alpha: isDark ? 0.20 : 0.12),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: teamColor.withValues(alpha: isDark ? 0.65 : 0.55),
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Remix.football_line, size: 18, color: teamColor),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '+ But $teamName',
                  style: TextStyle(
                    color: context.colors.foreground50,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LiveWinsBoard extends ConsumerStatefulWidget {
  const LiveWinsBoard({
    required this.session,
    required this.editable,
    this.players = const [],
    super.key,
  });
  final Session session;
  final bool editable;
  final List<SessionParticipantDetail> players;
  @override
  ConsumerState<LiveWinsBoard> createState() => _LiveWinsBoardState();
}

class _LiveWinsBoardState extends ConsumerState<LiveWinsBoard> {
  bool busy = false;
  Future<void> goal(Team team) async {
    if (busy || !widget.editable) return;
    setState(() => busy = true);
    final sessionId = widget.session.id;
    final group = ref.read(activeTeamIdProvider);
    try {
      final action = await showGoalAttributionSheet(
        context: context,
        team: team,
        teamName: widget.session.teamName(team),
        teamColor: widget.session.teamColor(context, team),
        players: widget.players
            .where(
              (p) =>
                  p.participation.sessionId == sessionId &&
                  p.participation.team == team,
            )
            .toList(),
      );
      if (!mounted ||
          !widget.editable ||
          widget.session.id != sessionId ||
          ref.read(activeTeamIdProvider) != group ||
          action == null) {
        return;
      }
      await ref.read(sessionsControllerProvider).recordLive(sessionId, action);
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is StateError ? e.message : 'Enregistrement impossible : $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> change(Team team, int delta) async {
    if (busy || !widget.editable) return;
    setState(() => busy = true);
    try {
      await ref.read(sessionsControllerProvider).recordLive(widget.session.id, {
        'type': 'win',
        'team': team.name.toUpperCase(),
        'delta': delta,
      });
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    return Column(
      children: [
        for (final t in Team.values)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: AppCard(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(
                    s.teamName(t),
                    style: TextStyle(
                      color: s.teamColor(context, t),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text('${[s.winsA, s.winsB, s.winsC][t.index]} victoires'),
                  Text(
                    '${widget.players.where((p) => p.participation.sessionId == s.id && p.participation.team == t).fold<int>(0, (sum, p) => sum + p.participation.goals) + [s.unassignedGoalsA, s.unassignedGoalsB, s.unassignedGoalsC][t.index]} but(s)',
                  ),
                  if (widget.editable)
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        IconButton(
                          tooltip: 'Retirer une victoire à ${s.teamName(t)}',
                          onPressed:
                              !busy && [s.winsA, s.winsB, s.winsC][t.index] > 0
                              ? () => change(t, -1)
                              : null,
                          icon: const Icon(Remix.subtract_line),
                        ),
                        Tooltip(
                          message: 'Ajouter une victoire à ${s.teamName(t)}',
                          child: FilledButton.icon(
                            key: ValueKey('tournament_win_${t.name}'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: busy ? null : () => change(t, 1),
                            icon: const Icon(Remix.add_line),
                            label: const Text('+ Victoire'),
                          ),
                        ),
                        OutlinedButton.icon(
                          key: ValueKey('tournament_goal_${t.name}'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(48, 48),
                          ),
                          onPressed: busy ? null : () => goal(t),
                          icon: const Icon(Remix.football_line),
                          label: const Text('+ But'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
