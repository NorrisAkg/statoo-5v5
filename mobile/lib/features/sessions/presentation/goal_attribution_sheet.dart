import 'package:flutter/material.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_row.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/primary_button.dart';
import '../../../core/widgets/soccer_shoe_icon.dart';
import '../domain/participation.dart';
import '../domain/session_summary.dart';

/// Opens the Team-First 2-step bottom sheet:
/// Step 1: Scorer (+ CSC / Unattributed skipping Step 2)
/// Step 2: Assister (scorer excluded, + "But solo (sans passeur)").
Future<Map<String, dynamic>?> showGoalAttributionSheet({
  required BuildContext context,
  required Team team,
  required String teamName,
  required Color teamColor,
  required List<SessionParticipantDetail> players,
  String? initialScorer,
  bool editing = false,
}) {
  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => GoalAttributionSheet(
      team: team,
      teamName: teamName,
      teamColor: teamColor,
      players: players,
      initialScorer: initialScorer,
      editing: editing,
    ),
  );
}

class GoalAttributionSheet extends StatefulWidget {
  const GoalAttributionSheet({
    required this.team,
    required this.teamName,
    required this.teamColor,
    required this.players,
    this.initialScorer,
    this.editing = false,
    super.key,
  });

  final Team team;
  final String teamName;
  final Color teamColor;
  final List<SessionParticipantDetail> players;
  final String? initialScorer;
  final bool editing;

  @override
  State<GoalAttributionSheet> createState() => _GoalAttributionSheetState();
}

class _GoalAttributionSheetState extends State<GoalAttributionSheet> {
  SessionParticipantDetail? _selectedScorer;
  bool _completed = false;
  List<SessionParticipantDetail> get _players =>
      widget.players.where((p) => p.participation.team == widget.team).toList();

  @override
  void initState() {
    super.initState();
    _selectedScorer = _players
        .where((p) => p.participation.id == widget.initialScorer)
        .firstOrNull;
  }

  String get _teamCode => switch (widget.team) {
    Team.a => 'A',
    Team.b => 'B',
    Team.c => 'C',
  };

  void _complete({String? playerId, String? assistId, bool ownGoal = false}) {
    if (_completed) return;
    _completed = true;
    Navigator.of(context).pop<Map<String, dynamic>>({
      'type': 'goal',
      'team': _teamCode,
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

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.78,
      ),
      decoration: BoxDecoration(
        color: colors.background900,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: colors.background700),
          left: BorderSide(color: colors.background700),
          right: BorderSide(color: colors.background700),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag handle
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
              const SizedBox(height: 14),

              // 2-step pill indicator (Wrap prevents overflow on 320dp / large text)
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  _StepPill(
                    label: isStep2
                        ? '✓ 1. Buteur (${_selectedScorer!.playerName})'
                        : '1. Buteur',
                    active: !isStep2,
                    completed: isStep2,
                  ),
                  Icon(
                    Remix.arrow_right_line,
                    size: 14,
                    color: colors.foreground400,
                  ),
                  _StepPill(
                    label: '2. Passeur',
                    active: isStep2,
                    completed: false,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (widget.editing) ...[
                const Text('Modifier le but · le score reste inchangé'),
                const SizedBox(height: 12),
              ],

              if (!isStep2)
                _buildScorerStep(context)
              else ...[
                _buildAssistStep(context),
                const SizedBox(height: 8),
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Annuler'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScorerStep(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: widget.teamColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'But pour ${widget.teamName}',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: colors.foreground50,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Icon(Remix.football_line, size: 18, color: colors.primary400),
          ],
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final player in _players)
              _PlayerChoiceTile(
                key: Key('scorer_tile_${player.participation.id}'),
                player: player,
                onTap: () => setState(() => _selectedScorer = player),
              ),
          ],
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          key: const Key('goal_csc_button'),
          onPressed: () => _complete(ownGoal: true),
          icon: const Icon(Remix.arrow_left_right_line, size: 18),
          label: const Text('But contre son camp (CSC · pas de passeur)'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, 48),
            foregroundColor: colors.foreground50,
            side: BorderSide(color: colors.background700),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: const Key('goal_unattributed_button'),
                onPressed: _complete,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: colors.foreground400,
                  side: BorderSide(color: colors.background700),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Remix.question_line),
                label: const Text('But non attribué'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  foregroundColor: colors.foreground400,
                ),
                child: const Text('Annuler'),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildAssistStep(BuildContext context) {
    final colors = context.colors;
    final scorer = _selectedScorer!;
    final teammates = _players
        .where((p) => p.participation.id != scorer.participation.id)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdaptiveRow(
          children: [
            Expanded(
              child: Row(
                children: [
                  SoccerShoeIcon(size: 18, color: colors.primary400),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'But de ${scorer.playerName} !',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: colors.foreground50,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: () => setState(() => _selectedScorer = null),
              icon: const Icon(Remix.arrow_go_back_line),
              label: Text(
                '← Changer',
                style: TextStyle(color: colors.foreground400),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Qui fait la passe décisive ? (1 tap pour valider)',
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: colors.foreground400),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final mate in teammates)
              _PlayerChoiceTile(
                key: Key('assist_tile_${mate.participation.id}'),
                player: mate,
                onTap: () => _complete(
                  playerId: scorer.participation.id,
                  assistId: mate.participation.id,
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        PrimaryButton(
          label: 'But solo (sans passeur)',
          icon: Remix.flashlight_line,
          onPressed: () => _complete(playerId: scorer.participation.id),
        ),
      ],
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
  Widget build(BuildContext context) {
    final colors = context.colors;
    final onPrimary = Theme.of(context).colorScheme.onPrimary;
    final bg = active
        ? colors.primary500
        : completed
        ? colors.primary500.withValues(alpha: 0.16)
        : colors.background800;
    final fg = active
        ? onPrimary
        : completed
        ? colors.primary400
        : colors.foreground400;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(
          color: active
              ? colors.primary500
              : completed
              ? colors.primary500.withValues(alpha: 0.4)
              : colors.background700,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _PlayerChoiceTile extends StatelessWidget {
  const _PlayerChoiceTile({
    required this.player,
    required this.onTap,
    super.key,
  });

  final SessionParticipantDetail player;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final goals = player.participation.goals;
    final assists = player.participation.assists;
    final statsLabel = [
      if (goals > 0) '${goals}B',
      if (assists > 0) '${assists}P',
    ].join(' · ');

    return Material(
      color: colors.background800,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52, minWidth: 140),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.background700),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InitialAvatar(
                initial: player.playerName.isEmpty
                    ? '?'
                    : player.playerName.characters.first.toUpperCase(),
                baseColor: InitialAvatar.colorForName(player.playerName),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  player.playerName,
                  style: TextStyle(
                    color: colors.foreground50,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (statsLabel.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  statsLabel,
                  style: TextStyle(
                    color: colors.primary400,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
