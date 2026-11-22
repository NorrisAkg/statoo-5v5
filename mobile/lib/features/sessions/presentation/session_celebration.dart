import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:remixicon/remixicon.dart';

import '../../ranking/domain/mvp_weights.dart';
import '../domain/match_mvp.dart';
import '../domain/participation.dart';
import '../domain/session.dart';
import '../domain/session_summary.dart';
import '../domain/team_appearance.dart';
import 'match_mvp_card.dart';

String sessionCelebrationMessage(Session session) {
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
    super.key,
  });

  final Session session;
  final List<SessionParticipantDetail> participants;
  final MvpWeights mvpWeights;
  final VoidCallback? onShareSummary;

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
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started && !MediaQuery.disableAnimationsOf(context)) {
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
    final mvps = computeMatchMvps(
      widget.session,
      widget.participants,
      weights: widget.mvpWeights,
    );
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return AlertDialog(
      scrollable: true,
      title: Text(sessionCelebrationMessage(widget.session)),
      content: Column(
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
          const Text('La séance est clôturée. Merci à tous les participants !'),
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
      actions: [
        if (widget.onShareSummary != null)
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: widget.onShareSummary,
            icon: const Icon(Remix.share_forward_line, size: 18),
            label: const Text('Partager le résumé'),
          ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Continuer'),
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
