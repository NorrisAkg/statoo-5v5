import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/primary_button.dart';

class GroupEntryScreen extends ConsumerWidget {
  const GroupEntryScreen({super.key});

  static const _featurePills = ['Matchs 5v5', 'Classement live', 'Finances'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final isCompactHeight = screenHeight < 680;

    final heroTop = isDark
        ? Color.lerp(colors.primary500, colors.background950, 0.70)!
        : colors.primary500;
    final heroBottom = isDark
        ? Color.lerp(colors.primary500, colors.background950, 0.90)!
        : Color.lerp(colors.primary500, Colors.black, 0.62)!;
    final heroText = isDark ? colors.foreground50 : colors.onHeader;
    final heroMuted = heroText.withValues(alpha: 0.82);

    final heroHeight = isCompactHeight ? 248.0 : 468.0;
    final emblemSize = isCompactHeight ? 54.0 : 76.0;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: colors.background950,
        body: SingleChildScrollView(
          child: Stack(
            children: [
              // ── Fond Hero courbé vert stade descendant derrière le haut de la Carte 1 ──
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: heroHeight,
                child: ClipRRect(
                  key: const Key('group_entry_pitch_hero'),
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.elliptical(
                      isCompactHeight ? 100 : 160,
                      isCompactHeight ? 52 : 115,
                    ),
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [heroTop, heroBottom],
                      ),
                    ),
                    child: CustomPaint(
                      painter: _PitchLinesPainter(
                        lineColor: (isDark ? colors.primary500 : Colors.white)
                            .withValues(alpha: isDark ? 0.16 : 0.12),
                      ),
                    ),
                  ),
                ),
              ),

              // ── Contenu complet (Hero + Cartes qui chevauchent la courbe) ──
              SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Zone texte & emblème du Hero
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            24,
                            isCompactHeight ? 10 : 28,
                            24,
                            isCompactHeight ? 14 : 26,
                          ),
                          child: Column(
                            children: [
                              Container(
                                width: emblemSize,
                                height: emblemSize,
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? colors.background950
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(
                                    isCompactHeight ? 16 : 20,
                                  ),
                                  border: isDark
                                      ? Border.all(
                                          color: colors.primary500.withValues(
                                            alpha: 0.45,
                                          ),
                                        )
                                      : null,
                                  boxShadow: [
                                    BoxShadow(
                                      color: (isDark
                                              ? colors.primary500
                                              : Colors.white)
                                          .withValues(
                                            alpha: isDark ? 0.25 : 0.34,
                                          ),
                                      blurRadius: 24,
                                      spreadRadius: 2,
                                    ),
                                  ],
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Positioned(
                                      top: isCompactHeight ? 7 : 10,
                                      child: Icon(
                                        Remix.football_fill,
                                        color: colors.primary500,
                                        size: isCompactHeight ? 16 : 20,
                                      ),
                                    ),
                                    Positioned(
                                      bottom: isCompactHeight ? 7 : 10,
                                      child: Icon(
                                        Remix.team_fill,
                                        color: colors.primary500,
                                        size: isCompactHeight ? 24 : 30,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(height: isCompactHeight ? 10 : 18),
                              Text(
                                'Bienvenue sur Statoo',
                                textAlign: TextAlign.center,
                                style: textTheme.headlineMedium?.copyWith(
                                  color: heroText,
                                  fontWeight: FontWeight.w700,
                                  fontSize: isCompactHeight ? 22 : 28,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              SizedBox(height: isCompactHeight ? 3 : 6),
                              Text(
                                'Votre groupe. Votre terrain.',
                                textAlign: TextAlign.center,
                                style: textTheme.bodyLarge?.copyWith(
                                  color: heroMuted,
                                  fontSize: isCompactHeight ? 13 : 16,
                                ),
                              ),
                              SizedBox(height: isCompactHeight ? 10 : 20),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final label in _featurePills)
                                    _HeroPill(
                                      label: label,
                                      foreground: heroText,
                                      isDark: isDark,
                                      accent: colors.primary500,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        // Espace entre les pilules et la Carte 1 (qui chevauche le fond vert)
                        SizedBox(height: isCompactHeight ? 4 : 18),

                        // ── Cartes d'action ──
                        Padding(
                          padding: EdgeInsets.fromLTRB(
                            isCompactHeight ? 20 : 28,
                            0,
                            isCompactHeight ? 20 : 28,
                            isCompactHeight ? 14 : 28,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Carte 1 : Démarrer un groupe (flottant sur la courbe verte)
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: colors.background900,
                                  borderRadius: BorderRadius.circular(18),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: isDark ? 0.34 : 0.10,
                                      ),
                                      blurRadius: 24,
                                      offset: const Offset(0, 10),
                                    ),
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: isDark ? 0.16 : 0.04,
                                      ),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Container(
                                        height: 5,
                                        color: colors.primary500,
                                      ),
                                      Padding(
                                        padding: EdgeInsets.all(
                                          isCompactHeight ? 14 : 20,
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Align(
                                              alignment: Alignment.centerLeft,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 4,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: colors.primary500
                                                      .withValues(alpha: 0.14),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                        999,
                                                      ),
                                                ),
                                                child: Text(
                                                  'NOUVEAU GROUPE',
                                                  style: textTheme.labelSmall
                                                      ?.copyWith(
                                                        color:
                                                            colors.primary500,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        letterSpacing: 0.6,
                                                      ),
                                                ),
                                              ),
                                            ),
                                            SizedBox(
                                              height: isCompactHeight ? 8 : 12,
                                            ),
                                            Text(
                                              'Démarrer un groupe',
                                              style: textTheme.titleLarge
                                                  ?.copyWith(
                                                    color: colors.foreground50,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            SizedBox(
                                              height: isCompactHeight ? 4 : 8,
                                            ),
                                            Text(
                                              'Créez votre équipe et ajoutez vos joueurs en 2 minutes. Partagez en ligne quand vous voulez.',
                                              style: textTheme.bodyMedium
                                                  ?.copyWith(
                                                    color: colors.foreground400,
                                                    height: 1.45,
                                                  ),
                                            ),
                                            SizedBox(
                                              height: isCompactHeight ? 12 : 20,
                                            ),
                                            PrimaryButton(
                                              label: 'Créer un groupe',
                                              icon: Remix.add_line,
                                              onPressed: () =>
                                                  context.push('/creer-equipe'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              SizedBox(height: isCompactHeight ? 10 : 18),

                              // Carte 2 : Rejoindre un groupe existant
                              AppCard(
                                padding: EdgeInsets.all(
                                  isCompactHeight ? 14 : 20,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: isCompactHeight ? 40 : 48,
                                          height: isCompactHeight ? 40 : 48,
                                          decoration: BoxDecoration(
                                            color: colors.primary500.withValues(
                                              alpha: 0.12,
                                            ),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Icon(
                                            Remix.links_line,
                                            color: colors.primary500,
                                            size: isCompactHeight ? 20 : 22,
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Déjà membre d’un groupe ?',
                                                style: textTheme.titleMedium
                                                    ?.copyWith(
                                                      color:
                                                          colors.foreground50,
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Avec vos identifiants personnels, collectifs ou un code d’invitation.',
                                                style: textTheme.bodyMedium
                                                    ?.copyWith(
                                                      color:
                                                          colors.foreground400,
                                                      height: 1.4,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(
                                      height: isCompactHeight ? 12 : 18,
                                    ),
                                    OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size.fromHeight(48),
                                        shape: const StadiumBorder(),
                                        side: BorderSide(
                                          color: colors.primary500,
                                          width: 1.5,
                                        ),
                                        foregroundColor: colors.primary500,
                                      ),
                                      onPressed: () => context.push(
                                        '/groupe-partage?installation=1',
                                      ),
                                      child: const Text(
                                        'Rejoindre un groupe',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(height: isCompactHeight ? 12 : 24),

                              // Pied hors ligne discret
                              Text(
                                'Vos données restent accessibles même hors ligne.',
                                textAlign: TextAlign.center,
                                style: textTheme.bodySmall?.copyWith(
                                  color: colors.foreground400,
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
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({
    required this.label,
    required this.foreground,
    required this.isDark,
    required this.accent,
  });

  final String label;
  final Color foreground;
  final bool isDark;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
      decoration: BoxDecoration(
        color: (isDark ? accent : Colors.white).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: (isDark ? accent : Colors.white).withValues(
            alpha: isDark ? 0.35 : 0.30,
          ),
        ),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: foreground,
          fontWeight: FontWeight.w500,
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
