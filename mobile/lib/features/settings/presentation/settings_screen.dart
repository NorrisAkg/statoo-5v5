import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/adaptive_row.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../../finance/application/finance_providers.dart';
import '../../players/application/players_provider.dart';
import '../../ranking/application/ranking_providers.dart';
import '../../ranking/presentation/mvp_rules_bottom_sheet.dart';
import '../../sessions/application/sessions_provider.dart';
import '../../shared/application/shared_providers.dart';
import '../../shared/data/collective_access.dart';
import '../../stats/application/stats_providers.dart';
import '../../team/application/team_provider.dart';
import '../../team/presentation/team_switcher_bottom_sheet.dart';
import '../application/settings_provider.dart';
import '../data/backup_service.dart';
import '../domain/backup_payload.dart';
import 'collective_access_section.dart';
import 'confirm_replacement.dart';
import 'financial_defaults_section.dart';
import 'mvp_weights_section.dart';
import 'preferences_section.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _fileBusy = false;
  bool _ruleBusy = false;
  String? _ruleError;

  Future<void> _fileAction(Future<void> Function() action) async {
    if (_fileBusy) return;
    setState(() => _fileBusy = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _fileBusy = false);
    }
  }

  Future<void> _ruleAction(Future<void> Function() action) async {
    if (_ruleBusy) return;
    setState(() {
      _ruleBusy = true;
      _ruleError = null;
    });
    try {
      await action();
    } on Object {
      if (mounted) {
        setState(
          () => _ruleError = 'Impossible d’enregistrer la règle. Réessayez.',
        );
      }
    } finally {
      if (mounted) setState(() => _ruleBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final minimum = ref.watch(minPlayersPerSessionProvider);
    final draw = ref.watch(tournamentDrawPointsProvider);
    ref.watch(sharedStatusProvider);
    final group = ref.watch(activeTeamIdProvider);
    final shared = ref.watch(sharedServiceProvider);
    final sharedMinimum =
        group != null &&
        (group == shared.groupId || shared.protectedGroups.contains(group));
    final weights = ref.watch(mvpWeightsProvider);
    final format = minimum.isEven
        ? '${minimum ~/ 2}v${minimum ~/ 2}'
        : '${minimum ~/ 2}v${minimum ~/ 2} (+1)';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Réglages'),
        leading: IconButton(
          tooltip: 'Retour',
          icon: const Icon(Remix.arrow_left_s_line),
          onPressed: () {
            if (Navigator.of(context).canPop()) context.pop();
          },
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            key: const ValueKey('settings-content'),
            padding: const EdgeInsets.all(16),
            children: [
              _buildSectionTitle(context, 'Apparence & Confort'),
              const PreferencesSection(),
              const SizedBox(height: 24),
              _buildSectionTitle(context, 'Terrain & Calcul du MVP'),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      sharedMinimum
                          ? 'Règles communes du groupe partagé · Consultation'
                          : group == null
                          ? 'Sélectionnez un groupe pour modifier ses règles.'
                          : 'Règles de ce groupe sur cet appareil',
                      style: TextStyle(
                        color: context.colors.foreground400,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Joueurs minimum requis',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(height: 1.5),
                    ),
                    Text(
                      'Format estimé : $format',
                      style: TextStyle(
                        color: context.colors.foreground400,
                        height: 1.5,
                      ),
                    ),
                    if (sharedMinimum)
                      const Text(
                        'Le minimum est partagé entre les membres ; il reste en consultation sur cet écran.',
                      ),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        IconButton(
                          tooltip: 'Diminuer le nombre minimal de joueurs',
                          onPressed:
                              group == null ||
                                  sharedMinimum ||
                                  _ruleBusy ||
                                  minimum <= 2
                              ? null
                              : () => _ruleAction(
                                  () => ref
                                      .read(
                                        minPlayersPerSessionProvider.notifier,
                                      )
                                      .setMinPlayers(minimum - 1),
                                ),
                          icon: const Icon(Remix.subtract_line),
                        ),
                        Text(
                          '$minimum',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        IconButton(
                          tooltip: 'Augmenter le nombre minimal de joueurs',
                          onPressed:
                              group == null ||
                                  sharedMinimum ||
                                  _ruleBusy ||
                                  minimum >= 30
                              ? null
                              : () => _ruleAction(
                                  () => ref
                                      .read(
                                        minPlayersPerSessionProvider.notifier,
                                      )
                                      .setMinPlayers(minimum + 1),
                                ),
                          icon: const Icon(Remix.add_line),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    const Text('Nul en tournoi (3 équipes)'),
                    const Text(
                      'Barème local de ce groupe : points attribués aux deux équipes en tête à égalité.',
                    ),
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      children: [
                        for (final value in [1, 2])
                          ChoiceChip(
                            label: Text('$value ${value == 1 ? 'pt' : 'pts'}'),
                            selected: draw == value,
                            selectedColor: context.colors.primary500,
                            backgroundColor: context.colors.background800,
                            disabledColor: context.colors.background800,
                            checkmarkColor: Theme.of(context)
                                .colorScheme
                                .onPrimary,
                            labelStyle: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  color:
                                      draw == value &&
                                          group != null &&
                                          !_ruleBusy
                                      ? Theme.of(context).colorScheme.onPrimary
                                      : context.colors.foreground50,
                                ),
                            onSelected: group == null || _ruleBusy
                                ? null
                                : (_) => _ruleAction(
                                    () => ref
                                        .read(
                                          tournamentDrawPointsProvider.notifier,
                                        )
                                        .setDrawPoints(value),
                                  ),
                          ),
                      ],
                    ),
                    if (_ruleError != null)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _ruleError!,
                          style: TextStyle(color: context.colors.danger),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              AppCard(
                child: weights.when(
                  loading: () => const LinearProgressIndicator(),
                  error: (error, stack) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Impossible de charger les pondérations MVP.'),
                      TextButton(
                        onPressed: () => ref.invalidate(mvpWeightsProvider),
                        child: const Text('Réessayer les pondérations'),
                      ),
                    ],
                  ),
                  data: (value) => ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    title: const Text('Pondération MVP personnalisée'),
                    subtitle: Text(
                      'Calcul local du groupe · Victoire ${formatMvpPoints(value.win)} · But ${formatMvpPoints(value.goal)} · Passe ${formatMvpPoints(value.assist)}',
                    ),
                    children: const [MvpWeightsSection()],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              _buildSectionTitle(context, 'Caisse & Cotisations'),
              const AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Montants du groupe · Modification selon vos droits'),
                    SizedBox(height: 8),
                    FinancialDefaultsSection(),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _buildSectionTitle(context, 'Sauvegarde locale & Portabilité'),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Dernière sauvegarde : non vérifiée'),
                    const SizedBox(height: 8),
                    const Text(
                      'Tous les groupes locaux de cet appareil, leurs joueurs, séances et finances. Les photos portables disponibles sont incluses.',
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Le partage ou le téléchargement est confié au système. Vérifiez que le fichier est bien conservé hors de cet appareil.',
                    ),
                    const SizedBox(height: 12),
                    PrimaryButton(
                      label: 'Exporter la sauvegarde',
                      onPressed: _fileBusy
                          ? null
                          : () =>
                                _fileAction(() => _handleBackup(context, ref)),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      icon: const Icon(Remix.download_cloud_2_line),
                      label: const Text('Restaurer un fichier'),
                      onPressed: _fileBusy
                          ? null
                          : () =>
                                _fileAction(() => _handleRestore(context, ref)),
                    ),
                    if (_fileBusy) ...[
                      const SizedBox(height: 12),
                      const Text('Préparation du fichier…'),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _buildSectionTitle(context, 'Groupe & Équipes'),
              _buildTeamSection(context, ref),
              if (group != null) ...[
                const SizedBox(height: 12),
                AppCard(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      shared.groupId == group
                          ? 'Gérer le groupe partagé'
                          : 'Activer le groupe partagé',
                    ),
                    subtitle: const Text(
                      'Accès, invitations, rôles et synchronisation',
                    ),
                    trailing: const Icon(Remix.arrow_right_s_line),
                    onTap: () => context.push(
                      shared.groupId == group
                          ? '/groupe-partage'
                          : '/groupe-partage?creation=1',
                    ),
                  ),
                ),
              ],
              if (group != null && CollectiveAccess(shared, group).allowed) ...[
                const SizedBox(height: 12),
                CollectiveAccessSection(
                  key: ValueKey('collective-access-$group-${shared.accountId}'),
                  access: CollectiveAccess(shared, group),
                  groupName: ref.watch(activeTeamProvider).value?.name ?? group,
                ),
              ],
              const SizedBox(height: 24),
              _buildSectionTitle(context, 'À propos'),
              const AppCard(child: Text('Statoo · Version 1.0.0')),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _handleBackup(BuildContext context, WidgetRef ref) async {
    try {
      final payload = await ref
          .read(backupServiceProvider)
          .exportAndShareBackup();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Fichier de sauvegarde préparé (${payload.players.length} joueurs, ${payload.sessions.length} séances). Vérifiez son enregistrement.',
          ),
        ),
      );
    } on Object {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Impossible de préparer la sauvegarde. Réessayez.'),
        ),
      );
    }
  }

  Future<void> _handleRestore(BuildContext context, WidgetRef ref) async {
    final colors = context.colors;
    try {
      final payload = await ref.read(backupServiceProvider).pickBackupFile();
      if (payload == null || !context.mounted) return;

      await _showRestoreDialog(context, ref, payload);
    } on Object catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: colors.background900,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colors.danger.withValues(alpha: 0.4)),
          ),
          content: Row(
            children: [
              Icon(Remix.error_warning_fill, color: colors.danger, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  e is FormatException
                      ? e.message
                      : 'Impossible de lire la sauvegarde. Réessayez.',
                  style: TextStyle(color: colors.foreground50),
                ),
              ),
            ],
          ),
        ),
      );
    }
  }

  Future<void> _showRestoreDialog(
    BuildContext context,
    WidgetRef ref,
    BackupPayload payload,
  ) async {
    final colors = context.colors;
    var isMerge = true;

    final teamName = payload.team?['name'] as String? ?? 'Équipe inconnue';
    final dateFormatted = DateFormat(
      "dd/MM/yyyy à HH'h'mm",
      'fr_FR',
    ).format(payload.exportedAt);

    final mode = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (_, setState) {
          return Dialog(
            backgroundColor: colors.background900,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: colors.background700),
            ),
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 20,
              vertical: 24,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Remix.download_cloud_2_line,
                        color: colors.primary500,
                        size: 28,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Restaurer une sauvegarde',
                        style: TextStyle(
                          color: colors.foreground50,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Fichier valide détecté',
                        style: TextStyle(
                          color: colors.primary500,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.background800,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: colors.background700),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          teamName,
                          style: TextStyle(
                            color: colors.foreground50,
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Exporté le $dateFormatted',
                          style: TextStyle(
                            color: colors.foreground400,
                            fontSize: 12,
                          ),
                        ),
                        const Divider(height: 18),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          runSpacing: 8,
                          children: [
                            Icon(
                              Remix.user_3_line,
                              size: 16,
                              color: colors.foreground400,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${payload.players.length} joueurs',
                              style: TextStyle(
                                color: colors.foreground200,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(width: 20),
                            Icon(
                              Remix.football_line,
                              size: 16,
                              color: colors.foreground400,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${payload.sessions.length} séances',
                              style: TextStyle(
                                color: colors.foreground200,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'CHOISIR LE MODE DE RESTAURATION',
                    style: TextStyle(
                      color: colors.foreground400,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Option 1 : Fusionner
                  GestureDetector(
                    onTap: () => setState(() => isMerge = true),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isMerge
                            ? colors.primary500.withValues(alpha: 0.1)
                            : colors.background800,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isMerge
                              ? colors.primary500
                              : colors.background700,
                          width: isMerge ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            isMerge
                                ? Remix.checkbox_circle_fill
                                : Remix.checkbox_blank_circle_line,
                            color: isMerge
                                ? colors.primary500
                                : colors.foreground400,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  runSpacing: 8,
                                  children: [
                                    Text(
                                      'Fusionner',
                                      style: TextStyle(
                                        color: colors.foreground50,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: colors.primary500.withValues(
                                          alpha: 0.2,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        'Recommandé',
                                        style: TextStyle(
                                          color: colors.primary400,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Conserve vos données actuelles et ajoute les joueurs et séances manquants sans doublon.',
                                  style: TextStyle(
                                    color: colors.foreground400,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Option 2 : Écraser
                  GestureDetector(
                    onTap: () => setState(() => isMerge = false),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: !isMerge
                            ? colors.danger.withValues(alpha: 0.1)
                            : colors.background800,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: !isMerge
                              ? colors.danger
                              : colors.background700,
                          width: !isMerge ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            !isMerge
                                ? Remix.checkbox_circle_fill
                                : Remix.checkbox_blank_circle_line,
                            color: !isMerge
                                ? colors.danger
                                : colors.foreground400,
                            size: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Remplacer tout',
                                  style: TextStyle(
                                    color: colors.foreground50,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Efface les données actuelles de l'appareil et applique le contenu exact du fichier.",
                                  style: TextStyle(
                                    color: colors.foreground400,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(dialogCtx).pop(),
                        child: Text(
                          'Annuler',
                          style: TextStyle(color: colors.foreground400),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isMerge
                              ? colors.primary500
                              : colors.danger,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                        ),
                        onPressed: () {
                          Navigator.of(dialogCtx).pop(isMerge);
                        },
                        child: Text(
                          isMerge
                              ? 'Fusionner les données'
                              : 'Remplacer les données',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (mode != null && context.mounted) {
      await _executeRestore(context, ref, payload, mode);
    }
  }

  Future<void> _executeRestore(
    BuildContext context,
    WidgetRef ref,
    BackupPayload payload,
    bool isMerge,
  ) async {
    final container = ProviderScope.containerOf(context, listen: false);
    Map<String, String>? expectedGroups;
    if (!isMerge) {
      final teams = await container.read(allTeamsProvider.future);
      if (!context.mounted ||
          !await confirmReplacement(context, payload, teams) ||
          !context.mounted) {
        return;
      }
      expectedGroups = {for (final team in teams) team.id: team.name};
    }
    final colors = context.colors;

    final navigator = Navigator.of(context, rootNavigator: true);
    final progressRoute = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const PopScope(
        canPop: false,
        child: AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('Restauration en cours...'),
            ],
          ),
        ),
      ),
    );
    navigator.push(progressRoute);
    var restored = false;

    try {
      final result = await container
          .read(backupServiceProvider)
          .restoreBackup(
            payload,
            merge: isMerge,
            expectedGroups: expectedGroups,
          );

      restored = true;
      await container.read(sharedServiceProvider).load();
      container
        ..invalidate(financialPointsProvider)
        ..invalidate(financialTotalsProvider);

      // Rechargement des notifiers avec persistance
      await container.read(hasTeamProvider.notifier).reloadFromDb();
      await container.read(activeTeamIdProvider.notifier).reloadFromDb();
      await container.read(minPlayersPerSessionProvider.notifier).reload();

      // Invalidation de tous les providers pour synchronisation immédiate de l'UI
      container
        ..invalidate(teamInfoProvider)
        ..invalidate(allTeamsProvider)
        ..invalidate(playersListProvider)
        ..invalidate(allSessionsProvider)
        ..invalidate(sessionsListProvider)
        ..invalidate(activeSessionIdProvider)
        ..invalidate(activeDraftSessionProvider)
        ..invalidate(tournamentDrawPointsProvider)
        ..invalidate(groupTotalsProvider)
        ..invalidate(standingsProvider)
        ..invalidate(standingsPerMatchProvider)
        ..invalidate(topScorersProvider)
        ..invalidate(topAssistsProvider)
        ..invalidate(topCardsProvider)
        ..invalidate(mvpWeightsProvider)
        ..invalidate(monthlyMvpRankingProvider)
        ..invalidate(playerOfTheMonthProvider);

      if (!context.mounted) return;
      if (progressRoute.isActive) navigator.removeRoute(progressRoute);

      final message =
          (isMerge
              ? 'Fusion réussie : +${result.importedPlayersCount} joueurs, +${result.importedSessionsCount} séances (${result.reusedPlayersCount} joueurs réconciliés)'
              : 'Restauration réussie : ${result.importedPlayersCount} joueurs et ${result.importedSessionsCount} séances restaurés') +
          (result.normalizedSessionsCount == 0
              ? ''
              : '\n${result.normalizedSessionsCount} séance(s) récupérée(s) en brouillon : résultat incomplet ou incohérent. Vérifiez-les avant clôture.') +
          result.photoWarning;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: colors.background900,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colors.primary500.withValues(alpha: 0.4)),
          ),
          content: Row(
            children: [
              Icon(
                Remix.checkbox_circle_fill,
                color: colors.primary500,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(color: colors.foreground50),
                ),
              ),
            ],
          ),
        ),
      );
    } on Object catch (e) {
      if (!context.mounted) return;
      if (progressRoute.isActive) navigator.removeRoute(progressRoute);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: colors.background900,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colors.danger.withValues(alpha: 0.4)),
          ),
          content: Row(
            children: [
              Icon(Remix.error_warning_fill, color: colors.danger, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  restored
                      ? 'Données restaurées. Actualisation impossible ; fermez puis rouvrez l’application.'
                      : e is FormatException
                      ? e.message
                      : 'Impossible de restaurer la sauvegarde. Réessayez.',
                  style: TextStyle(color: colors.foreground50),
                ),
              ),
            ],
          ),
        ),
      );
    } finally {
      if (progressRoute.isActive) navigator.removeRoute(progressRoute);
    }
  }

  Widget _buildTeamSection(BuildContext context, WidgetRef ref) {
    final activeTeam = ref.watch(activeTeamProvider).value;
    final allTeams = ref.watch(allTeamsProvider).value ?? const [];
    final countsAsync = activeTeam != null
        ? ref.watch(teamCountsProvider(activeTeam.id))
        : null;

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: context.colors.primary500.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: context.colors.primary500.withValues(alpha: 0.3),
                  ),
                ),
                child: Center(
                  child: Text(
                    activeTeam?.name.isNotEmpty == true
                        ? activeTeam!.name.substring(0, 1).toUpperCase()
                        : 'E',
                    style: TextStyle(
                      color: context.colors.primary500,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AdaptiveRow(
                      children: [
                        Flexible(
                          child: Text(
                            activeTeam?.displayName ??
                                'Aucun groupe sélectionné',
                            style: TextStyle(
                              color: context.colors.foreground50,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: context.colors.primary500.withValues(
                              alpha: 0.2,
                            ),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Actif',
                            style: TextStyle(
                              color: context.colors.primary400,
                              fontWeight: FontWeight.bold,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${activeTeam?.format ?? "5v5"}${activeTeam?.location != null ? " · ${activeTeam!.location}" : ""}',
                      style: TextStyle(
                        color: context.colors.foreground400,
                        fontSize: 13,
                      ),
                    ),
                    if (countsAsync != null)
                      countsAsync.maybeWhen(
                        data: (counts) => Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            '${counts['players'] ?? 0} joueurs · ${counts['sessions'] ?? 0} séances enregistrées',
                            style: TextStyle(
                              color: context.colors.foreground500,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        orElse: () => const SizedBox.shrink(),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: context.colors.background700, height: 1),
          const SizedBox(height: 12),
          AdaptiveRow(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Remix.arrow_left_right_line, size: 16),
                  label: Text(
                    allTeams.length > 1
                        ? 'Changer (${allTeams.length})'
                        : 'Changer',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.colors.primary400,
                    side: BorderSide(
                      color: context.colors.primary500.withValues(alpha: 0.4),
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => unawaited(showTeamSwitcher(context)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  icon: const Icon(Remix.add_line, size: 16),
                  label: const Text('Nouveau'),
                  style: ElevatedButton.styleFrom(
                    foregroundColor: context.colors.background950,
                    backgroundColor: context.colors.primary500,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => unawaited(context.push('/creer-equipe')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, left: 4),
      child: Text(
        title,
        style: TextStyle(
          color: context.colors.foreground50,
          fontSize: 18,
          height: 1.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
