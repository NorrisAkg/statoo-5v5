import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_row.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/soccer_shoe_icon.dart';
import '../domain/participation.dart';
import '../domain/session.dart';
import '../domain/session_summary.dart';
import '../domain/team_appearance.dart';

/// Selection only: the caller persists the existing atomic goal payload.
Future<Map<String, dynamic>?> showGoalAttributionSheet({
  required BuildContext context,
  required Team team,
  required String teamName,
  required Color teamColor,
  required List<SessionParticipantDetail> players,
  Session? session,
  String? initialScorer,
  bool editing = false,
}) => showModalBottomSheet<Map<String, dynamic>>(
  context: context,
  isScrollControlled: true,
  backgroundColor: Colors.transparent,
  constraints: const BoxConstraints(maxWidth: 640),
  builder: (context) => GoalAttributionSheet(
    team: team,
    teamName: teamName,
    teamColor: teamColor,
    players: players,
    session: session,
    initialScorer: initialScorer,
    editing: editing,
  ),
);

class GoalAttributionSheet extends StatefulWidget {
  const GoalAttributionSheet({
    required this.team,
    required this.teamName,
    required this.teamColor,
    required this.players,
    this.session,
    this.initialScorer,
    this.editing = false,
    super.key,
  });
  final Team team;
  final String teamName;
  final Color teamColor;
  final List<SessionParticipantDetail> players;
  final Session? session;
  final String? initialScorer;
  final bool editing;
  @override
  State<GoalAttributionSheet> createState() => _GoalAttributionSheetState();
}

class _GoalAttributionSheetState extends State<GoalAttributionSheet> {
  SessionParticipantDetail? _selectedScorer;
  bool _completed = false;
  List<SessionParticipantDetail> get _players => widget.players
      .where(
        (p) =>
            p.participation.team == widget.team &&
            (widget.session == null ||
                p.participation.sessionId == widget.session!.id),
      )
      .toList();
  bool get _canAct =>
      mounted && !_completed && ModalRoute.of(context)?.isCurrent != false;
  bool get _missingInitial =>
      widget.initialScorer != null &&
      !_players.any((p) => p.participation.id == widget.initialScorer);

  @override
  void initState() {
    super.initState();
    _selectedScorer = _players
        .where((p) => p.participation.id == widget.initialScorer)
        .firstOrNull;
  }

  void _chooseScorer(SessionParticipantDetail player) {
    if (!_canAct || _selectedScorer != null) return;
    setState(() => _selectedScorer = player);
    _scrollToTop();
  }

  final _scroll = ScrollController();
  void _scrollToTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _changeScorer() {
    if (!_canAct) return;
    setState(() => _selectedScorer = null);
    _scrollToTop();
  }

  void _cancel() {
    if (!_canAct) return;
    _completed = true;
    Navigator.of(context).pop();
  }

  void _complete({String? playerId, String? assistId, bool ownGoal = false}) {
    if (!_canAct) return;
    final ids = _players.map((p) => p.participation.id).toSet();
    if (playerId == null) {
      if (_selectedScorer != null || assistId != null) return;
    } else if (_selectedScorer?.participation.id != playerId ||
        !ids.contains(playerId) ||
        assistId == playerId ||
        (assistId != null && !ids.contains(assistId))) {
      return;
    }
    _completed = true;
    Navigator.of(context).pop<Map<String, dynamic>>({
      'type': 'goal',
      'team': widget.team.name.toUpperCase(),
      'player': playerId,
      'assist': assistId,
      'delta': 1,
      if (ownGoal) 'ownGoal': true,
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isStep2 = _selectedScorer != null;
    final media = MediaQuery.of(context);
    final available = math.max<double>(
      0,
      media.size.height - media.viewInsets.bottom - media.padding.top,
    );
    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxWidth: 640, maxHeight: available * .9),
        decoration: BoxDecoration(
          color: colors.background900,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: colors.background700),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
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
                Semantics(
                  liveRegion: true,
                  label:
                      'Étape ${isStep2 ? 2 : 1} sur 2 : ${isStep2 ? 'Passeur' : 'Buteur'}',
                  child: ExcludeSemantics(
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _StepPill(
                          label: isStep2 ? '1. Buteur choisi' : '1. Buteur',
                          active: !isStep2,
                          completed: isStep2,
                        ),
                        Icon(
                          Remix.arrow_right_line,
                          size: 18,
                          color: colors.foreground400,
                        ),
                        _StepPill(
                          label: '2. Passeur',
                          active: isStep2,
                          completed: false,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _AttributionContext(
                  session: widget.session,
                  team: widget.team,
                  teamName: widget.teamName,
                ),
                const SizedBox(height: 16),
                if (widget.editing) ...[
                  const Text('Modifier le but · le score reste inchangé'),
                  const SizedBox(height: 12),
                ],
                if (isStep2)
                  _buildAssistStep(context)
                else
                  _buildScorerStep(context),
                const SizedBox(height: 12),
                TextButton(
                  key: const ValueKey('attribution-cancel'),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: _cancel,
                  child: const Text('Annuler'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScorerStep(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Icon(Remix.football_line, size: 24, color: widget.teamColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'But pour ${widget.teamName}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        'Choisissez le buteur, puis le passeur ou « But solo ».',
        style: Theme.of(context).textTheme.bodyMedium,
      ),
      if (_missingInitial) ...[
        const SizedBox(height: 12),
        const Text(
          'Le buteur initial n’est plus disponible. Choisissez une nouvelle attribution.',
        ),
      ],
      const SizedBox(height: 16),
      if (_players.isEmpty)
        const Text('Aucun joueur disponible dans cette équipe.')
      else
        _PlayerChoices(
          players: _players,
          assist: false,
          onChoose: _chooseScorer,
        ),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        key: const Key('goal_csc_button'),
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
        onPressed: () => _complete(ownGoal: true),
        icon: const Icon(Remix.arrow_left_right_line, size: 18),
        label: const Text(
          'But contre son camp (CSC · pas de passeur)',
          textAlign: TextAlign.center,
        ),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        key: const Key('goal_unattributed_button'),
        style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
        onPressed: _complete,
        icon: const Icon(Remix.question_line, size: 18),
        label: const Text('But non attribué'),
      ),
    ],
  );

  Widget _buildAssistStep(BuildContext context) {
    final scorer = _selectedScorer!;
    final teammates = _players
        .where((p) => p.participation.id != scorer.participation.id)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            SoccerShoeIcon(size: 18, color: context.colors.primary400),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'But de ${scorer.playerName} !',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Qui fait la passe décisive ? (1 tap pour valider)',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        if (teammates.isEmpty)
          const Text('Aucun coéquipier disponible pour la passe.')
        else
          _PlayerChoices(
            players: teammates,
            assist: true,
            onChoose: (mate) => _complete(
              playerId: scorer.participation.id,
              assistId: mate.participation.id,
            ),
          ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: 'But solo (sans passeur)',
          icon: Remix.flashlight_line,
          onPressed: () => _complete(playerId: scorer.participation.id),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          key: const ValueKey('attribution-change-scorer'),
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: _changeScorer,
          icon: const Icon(Remix.arrow_go_back_line),
          label: const Text('Changer de buteur'),
        ),
      ],
    );
  }
}

class _AttributionContext extends StatelessWidget {
  const _AttributionContext({
    required this.session,
    required this.team,
    required this.teamName,
  });
  final Session? session;
  final Team team;
  final String teamName;
  @override
  Widget build(BuildContext context) {
    final s = session;
    final tournament = s?.sessionType == SessionType.tournament3;
    return AppCard(
      key: const ValueKey('attribution-context'),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            s == null
                ? 'Score indisponible'
                : tournament
                ? 'Victoires actuelles'
                : 'Score actuel',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          if (s == null)
            Text('Équipe ${team.name.toUpperCase()} · $teamName')
          else
            AdaptiveRow(
              minimumRowWidth: tournament ? 480 : 300,
              children: [
                for (final t in [Team.a, Team.b, if (tournament) Team.c]) ...[
                  if (t != Team.a) const SizedBox(width: 12),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            effectiveTeamName(t, s.teamNames),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${tournament ? [s.winsA, s.winsB, s.winsC][t.index] : [s.scoreA, s.scoreB][t.index] ?? '—'}',
                          key: ValueKey('attribution-value-${t.name}'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          if (tournament) ...[
            const SizedBox(height: 8),
            Text(
              'Un but ne modifie pas les victoires.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _PlayerChoices extends StatelessWidget {
  const _PlayerChoices({
    required this.players,
    required this.assist,
    required this.onChoose,
  });
  final List<SessionParticipantDetail> players;
  final bool assist;
  final ValueChanged<SessionParticipantDetail> onChoose;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final columns = constraints.maxWidth >= 320 && scale <= 1.15 ? 2 : 1;
      return Column(
        children: [
          for (var i = 0; i < players.length; i += columns) ...[
            if (i > 0) const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (
                    var j = i;
                    j < math.min(i + columns, players.length);
                    j++
                  ) ...[
                    if (j > i) const SizedBox(width: 10),
                    Expanded(
                      child: _PlayerChoiceTile(
                        key: ValueKey(
                          '${assist ? 'assist' : 'scorer'}_tile_${players[j].participation.id}',
                        ),
                        player: players[j],
                        assist: assist,
                        onTap: () => onChoose(players[j]),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

class _PlayerChoiceTile extends StatelessWidget {
  const _PlayerChoiceTile({
    required this.player,
    required this.assist,
    required this.onTap,
    super.key,
  });
  final SessionParticipantDetail player;
  final bool assist;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final p = player.participation;
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        alignment: Alignment.centerLeft,
        minimumSize: const Size(48, 56),
        padding: const EdgeInsets.all(12),
        backgroundColor: context.colors.background800,
        foregroundColor: context.colors.foreground50,
        side: BorderSide(color: context.colors.background700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      onPressed: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ExcludeSemantics(
            child: InitialAvatar(
              initial: player.playerName.isEmpty
                  ? '?'
                  : player.playerName.characters.first.toUpperCase(),
              baseColor: InitialAvatar.colorForName(player.playerName),
              size: 24,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            player.playerName,
            semanticsLabel:
                'Choisir ${player.playerName} comme ${assist ? 'passeur' : 'buteur'}',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (p.goals > 0 || p.assists > 0) ...[
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              children: [
                if (!assist && p.goals > 0)
                  Text(
                    '${p.goals}B',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                if (p.assists > 0)
                  Text(
                    '${p.assists}P',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StepPill extends StatelessWidget {
  const _StepPill({
    required this.label,
    required this.active,
    required this.completed,
  });
  final String label;
  final bool active;
  final bool completed;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: active ? context.colors.primary500 : context.colors.background800,
      borderRadius: BorderRadius.circular(24),
      border: Border.all(
        color: completed
            ? context.colors.primary500
            : context.colors.background700,
      ),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (completed) ...[
          Icon(Remix.check_line, size: 16, color: context.colors.primary500),
          const SizedBox(width: 6),
        ],
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: active
                ? Theme.of(context).colorScheme.onPrimary
                : context.colors.foreground50,
          ),
        ),
      ],
    ),
  );
}
