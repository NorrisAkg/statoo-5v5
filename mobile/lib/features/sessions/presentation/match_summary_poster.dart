import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/primary_button.dart';
import '../../ranking/application/file_export_platform.dart';
import '../../ranking/domain/mvp_weights.dart';
import '../domain/match_mvp.dart';
import '../domain/participation.dart';
import '../domain/session.dart';
import '../domain/session_summary.dart';
import '../domain/team_appearance.dart';
import 'match_mvp_card.dart';
import 'session_team_colors.dart';

class MatchSummaryPoster extends StatelessWidget {
  const MatchSummaryPoster({
    required this.session,
    required this.participants,
    required this.groupName,
    required this.formattedDate,
    this.mvpWeights = MvpWeights.defaults,
    super.key,
  });

  final Session session;
  final List<SessionParticipantDetail> participants;
  final String groupName;
  final String formattedDate;
  final MvpWeights mvpWeights;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isTournament = session.sessionType == SessionType.tournament3;
    final colorA = session.teamColor(context, Team.a);
    final colorB = session.teamColor(context, Team.b);
    final colorC = session.teamColor(context, Team.c);
    final nameA = effectiveTeamName(Team.a, session.teamNames);
    final nameB = effectiveTeamName(Team.b, session.teamNames);
    final nameC = effectiveTeamName(Team.c, session.teamNames);
    final mvps = computeMatchMvps(session, participants, weights: mvpWeights);

    final scorersA = participants
        .where((p) => p.participation.team == Team.a && p.participation.goals > 0)
        .toList();
    final scorersB = participants
        .where((p) => p.participation.team == Team.b && p.participation.goals > 0)
        .toList();
    final scorersC = participants
        .where((p) => p.participation.team == Team.c && p.participation.goals > 0)
        .toList();
    final hasAnyGoals =
        scorersA.isNotEmpty || scorersB.isNotEmpty || scorersC.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: colors.background900,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.background700),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // En-tête aux couleurs d'équipe (dégradé 18 % cohérent avec SessionHeader)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  colorA.withValues(alpha: 0.18),
                  colors.background900,
                  colorB.withValues(alpha: 0.18),
                ],
              ),
            ),
            child: Column(
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Icon(
                      Remix.football_fill,
                      size: 16,
                      color: colors.primary500,
                    ),
                    Text(
                      groupName,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: colors.foreground50,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  formattedDate,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colors.foreground400,
                  ),
                ),
                const SizedBox(height: 14),
                if (!isTournament)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                        child: _PosterTeamLabel(name: nameA, color: colorA),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${session.scoreA ?? 0}',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineLarge
                                  ?.copyWith(
                                    color: colors.foreground50,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: Text(
                                '–',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall
                                    ?.copyWith(color: colors.foreground400),
                              ),
                            ),
                            Text(
                              '${session.scoreB ?? 0}',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineLarge
                                  ?.copyWith(
                                    color: colors.foreground50,
                                    fontWeight: FontWeight.w800,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: _PosterTeamLabel(name: nameB, color: colorB),
                      ),
                    ],
                  )
                else
                  Column(
                    children: [
                      _TournamentPosterRow(
                        name: nameA,
                        wins: session.winsA,
                        color: colorA,
                      ),
                      const SizedBox(height: 6),
                      _TournamentPosterRow(
                        name: nameB,
                        wins: session.winsB,
                        color: colorB,
                      ),
                      const SizedBox(height: 6),
                      _TournamentPosterRow(
                        name: nameC,
                        wins: session.winsC,
                        color: colorC,
                      ),
                    ],
                  ),
              ],
            ),
          ),
          if (hasAnyGoals) ...[
            Divider(height: 1, color: colors.background700),
            Padding(
              padding: const EdgeInsets.all(14),
              child: isTournament
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (scorersA.isNotEmpty)
                          _PosterScorersList(
                            teamName: nameA,
                            color: colorA,
                            scorers: scorersA,
                          ),
                        if (scorersB.isNotEmpty) ...[
                          if (scorersA.isNotEmpty) const SizedBox(height: 8),
                          _PosterScorersList(
                            teamName: nameB,
                            color: colorB,
                            scorers: scorersB,
                          ),
                        ],
                        if (scorersC.isNotEmpty) ...[
                          if (scorersA.isNotEmpty || scorersB.isNotEmpty)
                            const SizedBox(height: 8),
                          _PosterScorersList(
                            teamName: nameC,
                            color: colorC,
                            scorers: scorersC,
                          ),
                        ],
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _PosterScorersColumn(scorers: scorersA),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _PosterScorersColumn(
                            scorers: scorersB,
                            alignEnd: true,
                          ),
                        ),
                      ],
                    ),
            ),
          ],
          if (mvps.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: MatchMvpCard(mvps: mvps, session: session, compact: true),
            ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            color: colors.background800,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'STATOO 5v5',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.primary500,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
                Text(
                  session.isRanked ? 'Séance classée' : 'Séance amicale',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: colors.foreground400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PosterTeamLabel extends StatelessWidget {
  const _PosterTeamLabel({required this.name, required this.color});

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(height: 4),
        Text(
          name,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: context.colors.foreground50,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _TournamentPosterRow extends StatelessWidget {
  const _TournamentPosterRow({
    required this.name,
    required this.wins,
    required this.color,
  });

  final String name;
  final int wins;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            name,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: colors.foreground50,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          wins > 1 ? '$wins victoires' : '$wins victoire',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _PosterScorersColumn extends StatelessWidget {
  const _PosterScorersColumn({
    required this.scorers,
    this.alignEnd = false,
  });

  final List<SessionParticipantDetail> scorers;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    if (scorers.isEmpty) return const SizedBox.shrink();
    final colors = context.colors;
    return Column(
      crossAxisAlignment:
          alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        for (final s in scorers)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Remix.football_line,
                  size: 13,
                  color: colors.foreground400,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    s.participation.goals > 1
                        ? '${s.displayName} ×${s.participation.goals}'
                        : s.displayName,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.foreground200,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _PosterScorersList extends StatelessWidget {
  const _PosterScorersList({
    required this.teamName,
    required this.color,
    required this.scorers,
  });

  final String teamName;
  final Color color;
  final List<SessionParticipantDetail> scorers;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          teamName,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        _PosterScorersColumn(scorers: scorers),
      ],
    );
  }
}

class MatchSummaryShareDialog extends ConsumerStatefulWidget {
  const MatchSummaryShareDialog({
    required this.session,
    required this.participants,
    required this.groupName,
    required this.formattedDate,
    this.mvpWeights = MvpWeights.defaults,
    super.key,
  });

  final Session session;
  final List<SessionParticipantDetail> participants;
  final String groupName;
  final String formattedDate;
  final MvpWeights mvpWeights;

  @override
  ConsumerState<MatchSummaryShareDialog> createState() =>
      _MatchSummaryShareDialogState();
}

class _MatchSummaryShareDialogState
    extends ConsumerState<MatchSummaryShareDialog> {
  final GlobalKey _posterKey = GlobalKey();
  bool _busy = false;
  String? _statusMessage;
  bool _isError = false;

  Future<void> _exportPng() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _statusMessage = null;
      _isError = false;
    });
    try {
      final boundary =
          _posterKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) {
        throw StateError("Impossible de capturer l'image du résumé.");
      }
      final image = await boundary.toImage(pixelRatio: 2.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null) {
        throw StateError("Échec de l'encodage PNG.");
      }
      final bytes = byteData.buffer.asUint8List();
      final d = widget.session.playedAt;
      final stamp =
          '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
      await ref.read(fileExportPlatformProvider).exportBytes(
        fileName: 'statoo_match_$stamp.png',
        bytes: bytes,
        mimeType: 'image/png',
      );
      if (!mounted) return;
      setState(() => _statusMessage = 'Résumé prêt au partage');
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _statusMessage = 'Partage impossible : $error';
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AlertDialog(
      scrollable: true,
      title: const Text('Résumé de match'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RepaintBoundary(
              key: _posterKey,
              child: MatchSummaryPoster(
                session: widget.session,
                participants: widget.participants,
                groupName: widget.groupName,
                formattedDate: widget.formattedDate,
                mvpWeights: widget.mvpWeights,
              ),
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(
                  _statusMessage!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: _isError ? colors.danger : colors.primary500,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            PrimaryButton(
              label: "Partager l'image",
              icon: Remix.share_forward_line,
              isLoading: _busy,
              onPressed: _busy ? null : () => unawaited(_exportPng()),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Fermer'),
        ),
      ],
    );
  }
}
