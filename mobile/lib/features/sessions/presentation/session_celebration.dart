import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../ranking/domain/mvp_weights.dart';
import '../domain/match_mvp.dart';
import '../domain/participation.dart';
import '../domain/session.dart';
import '../domain/session_summary.dart';
import '../domain/team_appearance.dart';
import 'match_mvp_card.dart';

String sessionCelebrationMessage(Session session) {
  if (session.sessionType == SessionType.classic2 &&
      (session.scoreA == null || session.scoreB == null)) {
    return 'Résultat indisponible';
  }
  final teams = session.sessionType == SessionType.tournament3
      ? Team.values
      : [Team.a, Team.b];
  final values = session.sessionType == SessionType.tournament3
      ? [session.winsA, session.winsB, session.winsC]
      : [session.scoreA ?? 0, session.scoreB ?? 0];
  final maximum = values.reduce(math.max);
  final winners = [
    for (var i = 0; i < teams.length; i++)
      if (values[i] == maximum) effectiveTeamName(teams[i], session.teamNames),
  ];
  if (winners.length == teams.length) return 'Bravo à tous pour cette séance !';
  if (winners.length == 1) return 'Bravo à ${winners.single} !';
  return 'Égalité entre ${winners.join(' et ')}. Bravo à tous !';
}

class SessionCelebration extends StatefulWidget {
  const SessionCelebration({
    required this.session,
    this.participants = const [],
    this.mvpWeights = MvpWeights.defaults,
    this.onShareSummary,
    this.onContinue,
    this.continueLabel = 'Continuer',
    this.effectsEnabled = true,
    super.key,
  });

  final Session session;
  final List<SessionParticipantDetail> participants;
  final MvpWeights mvpWeights;
  final VoidCallback? onShareSummary;
  final VoidCallback? onContinue;
  final String continueLabel;
  final bool effectsEnabled;

  @override
  State<SessionCelebration> createState() => _SessionCelebrationState();
}

class _SessionCelebrationState extends State<SessionCelebration>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  bool _started = false;
  bool _decided = false;

  void _choose(VoidCallback action) {
    if (!mounted || _decided || ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    _decided = true;
    action();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started &&
        widget.effectsEnabled &&
        !MediaQuery.disableAnimationsOf(context)) {
      _started = true;
      _animation.forward();
    }
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final participants = widget.participants
        .where((p) => p.participation.sessionId == widget.session.id)
        .toList();
    final mvps = computeMatchMvps(
      widget.session,
      participants,
      weights: widget.mvpWeights,
    );
    final reduceMotion =
        !widget.effectsEnabled || MediaQuery.disableAnimationsOf(context);
    final tournament = widget.session.sessionType == SessionType.tournament3;
    final colors = context.colors;
    final compactMargins =
        MediaQuery.sizeOf(context).width < 360 &&
        MediaQuery.textScalerOf(context).scale(16) > 24;
    final message = sessionCelebrationMessage(widget.session);

    return AlertDialog(
      scrollable: true,
      constraints: const BoxConstraints(maxWidth: 560),
      insetPadding: EdgeInsets.symmetric(
        horizontal: compactMargins ? 8 : 16,
        vertical: 24,
      ),
      titlePadding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      contentPadding: EdgeInsets.fromLTRB(
        compactMargins ? 12 : 16,
        16,
        compactMargins ? 12 : 16,
        0,
      ),
      actionsPadding: const EdgeInsets.all(16),
      title: const Text('Coup de sifflet final'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!reduceMotion)
              ExcludeSemantics(
                child: SizedBox(
                  height: 80,
                  width: 260,
                  child: AnimatedBuilder(
                    animation: _animation,
                    builder: (context, _) => CustomPaint(
                      key: const ValueKey('celebration-confetti'),
                      painter: _Confetti(
                        _animation.value,
                        Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ),
              ),
            Icon(Remix.trophy_line, color: colors.gold, size: 32),
            const SizedBox(height: 12),
            const Text('Séance clôturée'),
            Text(
              '${tournament ? 'Tournoi · 3 équipes' : 'Match · 2 équipes'} · ${widget.session.isRanked ? 'Classé' : 'Amical'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Text(message, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 16),
            AppCard(
              padding: EdgeInsets.symmetric(
                horizontal: compactMargins ? 8 : 12,
                vertical: 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Résultat final',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  for (final team
                      in widget.session.sessionType == SessionType.tournament3
                          ? Team.values
                          : [Team.a, Team.b]) ...[
                    Text(
                      '${widget.session.teamName(team)} · ${tournament ? 'Victoires' : 'Buts'}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      '${tournament ? [widget.session.winsA, widget.session.winsB, widget.session.winsC][team.index] : [widget.session.scoreA, widget.session.scoreB][team.index] ?? '—'}',
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    for (final player in participants.where(
                      (p) =>
                          p.participation.team == team &&
                          (p.participation.goals > 0 ||
                              p.participation.assists > 0),
                    ))
                      Text(
                        '${player.displayName} · ${player.participation.goals} but(s) · ${player.participation.assists} passe(s)',
                      ),
                    if ([
                          widget.session.unassignedGoalsA,
                          widget.session.unassignedGoalsB,
                          widget.session.unassignedGoalsC,
                        ][team.index] >
                        0)
                      Text(
                        '${[widget.session.unassignedGoalsA, widget.session.unassignedGoalsB, widget.session.unassignedGoalsC][team.index]} but(s) non attribué(s)',
                      ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
            if (mvps.isEmpty) ...[
              const SizedBox(height: 16),
              const Text('MVP indisponible · aucune participation'),
            ],
            if (mvps.isNotEmpty) ...[
              const SizedBox(height: 14),
              if (reduceMotion)
                MatchMvpCard(mvps: mvps, session: widget.session, compact: true)
              else
                AnimatedBuilder(
                  animation: _animation,
                  builder: (context, child) {
                    final t = Curves.easeOutBack.transform(
                      (_animation.value * 2.2).clamp(0.0, 1.0),
                    );
                    return Opacity(
                      opacity: t.clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 0.92 + 0.08 * t,
                        child: child,
                      ),
                    );
                  },
                  child: MatchMvpCard(
                    mvps: mvps,
                    session: widget.session,
                    compact: true,
                  ),
                ),
            ],
          ],
        ),
      ),
      actions: [
        SizedBox(
          width: double.infinity,
          child: Column(
            key: const ValueKey('celebration-actions'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.onShareSummary != null) ...[
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  onPressed: () => _choose(widget.onShareSummary!),
                  icon: const Icon(Remix.share_forward_line, size: 18),
                  label: const Text(
                    'Partager le résumé',
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: () => _choose(
                  widget.onContinue ?? () => Navigator.of(context).pop(),
                ),
                child: Text(widget.continueLabel, textAlign: TextAlign.center),
              ),
              const SizedBox(height: 8),
              TextButton(
                style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: () => _choose(() => Navigator.of(context).pop()),
                child: const Text(
                  'Fermer le résumé',
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Confetti extends CustomPainter {
  _Confetti(this.progress, this.color);
  final double progress;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    if (progress >= 1) return;
    final paint = Paint()..color = color.withValues(alpha: 1 - progress);
    for (var i = 0; i < 24; i++) {
      final x = (i * 47 % 260) / 260 * size.width;
      final y = ((i * 13 % 40) + progress * 80) % size.height;
      canvas.drawRect(Rect.fromLTWH(x, y, 5, 9), paint);
    }
  }

  @override
  bool shouldRepaint(_Confetti oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
