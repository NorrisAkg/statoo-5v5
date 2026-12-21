import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/primary_button.dart';

class GroupEntryScreen extends StatefulWidget {
  const GroupEntryScreen({super.key});
  @override
  State<GroupEntryScreen> createState() => _GroupEntryState();
}

class _GroupEntryState extends State<GroupEntryScreen> {
  bool _navigating = false;

  Future<void> _open(String path) async {
    if (!mounted || _navigating || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    setState(() => _navigating = true);
    try {
      await context.push<void>(path);
    } finally {
      if (mounted) setState(() => _navigating = false);
    }
  }

  Widget _choice({
    required String title,
    required String description,
    required IconData icon,
    required Widget action,
  }) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(icon, color: colors.primary500, size: 28),
              Text(
                title,
                style: text.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            description,
            style: text.bodyMedium?.copyWith(
              color: colors.foreground400,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 16),
          action,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Theme.of(context).textTheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.pageOverlayStyle(Theme.of(context).brightness),
      child: Scaffold(
        backgroundColor: colors.background950,
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                key: const ValueKey('welcome-content'),
                constraints: const BoxConstraints(maxWidth: 640),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      key: const Key('group_entry_pitch_hero'),
                      height: 176,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: colors.background700),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            colors.primary500.withValues(alpha: 0.22),
                            colors.background900,
                          ],
                        ),
                      ),
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: ExcludeSemantics(
                              child: CustomPaint(
                                painter: _PitchLinesPainter(
                                  lineColor: colors.primary500.withValues(
                                    alpha: 0.25,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 16,
                            right: 16,
                            bottom: 16,
                            child: Wrap(
                              spacing: 12,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Icon(
                                  Remix.football_line,
                                  color: colors.primary500,
                                  size: 32,
                                ),
                                Text(
                                  'STATOO',
                                  style: text.headlineSmall?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: colors.foreground50,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Prêts pour le coup d’envoi\u00a0?',
                      style: text.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Créez votre groupe hors ligne. Connectez-vous pour rejoindre ou synchroniser un groupe partagé.',
                      style: text.bodyMedium?.copyWith(
                        color: colors.foreground400,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 24),
                    _choice(
                      title: 'Démarrer un groupe',
                      description: 'Ajoutez vos joueurs, tirez les équipes au sort et suivez vos matchs, statistiques et cotisations.',
                      icon: Remix.shield_line,
                      action: PrimaryButton(
                        label: 'Créer un groupe',
                        icon: Remix.add_line,
                        onPressed: _navigating
                            ? null
                            : () => unawaited(_open('/creer-equipe')),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _choice(
                      title: 'Déjà membre d’un groupe ?',
                      description: 'Rejoignez le groupe avec vos identifiants personnels, collectifs ou un code d’invitation.',
                      icon: Remix.links_line,
                      action: OutlinedButton(
                        onPressed: _navigating
                            ? null
                            : () => unawaited(
                                _open('/groupe-partage?installation=1'),
                              ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 52),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 16,
                          ),
                          foregroundColor: colors.primary500,
                          side: BorderSide(color: colors.primary500),
                          shape: const StadiumBorder(),
                          textStyle: text.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            height: 1.5,
                          ),
                        ),
                        child: const Text(
                          'Rejoindre un groupe',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PitchLinesPainter extends CustomPainter {
  const _PitchLinesPainter({required this.lineColor});

  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;

    final midX = size.width / 2;
    final midY = size.height * 0.42;

    // Ligne médiane verticale + rond central
    canvas
      ..drawLine(Offset(midX, 0), Offset(midX, size.height), paint)
      ..drawCircle(Offset(midX, midY), size.width * 0.145, paint);

    // Grandes surfaces + petites surfaces + arcs de cercle gauche/droite
    final bigW = size.width * 0.17;
    final bigH = size.height * 0.50;
    final bigTop = midY - bigH / 2;
    final smallW = size.width * 0.065;
    final smallH = size.height * 0.24;
    final smallTop = midY - smallH / 2;
    final arcR = size.width * 0.075;

    canvas
      ..drawRect(Rect.fromLTWH(-2, bigTop, bigW + 2, bigH), paint)
      ..drawRect(Rect.fromLTWH(-2, smallTop, smallW + 2, smallH), paint)
      ..drawArc(
        Rect.fromCircle(center: Offset(bigW - arcR * 0.45, midY), radius: arcR),
        -math.pi / 2.6,
        math.pi / 1.3,
        false,
        paint,
      )
      ..drawRect(
        Rect.fromLTWH(size.width - bigW, bigTop, bigW + 2, bigH),
        paint,
      )
      ..drawRect(
        Rect.fromLTWH(size.width - smallW, smallTop, smallW + 2, smallH),
        paint,
      )
      ..drawArc(
        Rect.fromCircle(
          center: Offset(size.width - bigW + arcR * 0.45, midY),
          radius: arcR,
        ),
        math.pi - math.pi / 2.6,
        math.pi / 1.3,
        false,
        paint,
      );
  }

  @override
  bool shouldRepaint(covariant _PitchLinesPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor;
}
