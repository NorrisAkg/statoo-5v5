import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/data/occurrence_registry.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_error_state.dart';
import '../../../core/widgets/app_form_dialog.dart';
import '../../../core/widgets/labeled_field.dart';
import '../../../core/widgets/primary_button.dart';
import '../../players/application/players_provider.dart';
import '../../players/domain/player.dart';
import '../../shared/application/shared_providers.dart';
import '../../team/application/team_provider.dart';
import '../application/finance_providers.dart';
import '../domain/financial_member_filter.dart';
import '../domain/financial_point.dart';
import '../domain/financial_report.dart';
import 'finance_format.dart';
import 'financial_member_card.dart';

final financialPeriodsProvider = FutureProvider<Map<String, FinancialPoint>>((
  ref,
) async {
  ref.watch(financialPointsProvider);
  final group = ref.watch(activeTeamIdProvider);
  if (group == null) return {};
  return await ref.watch(financeRepositoryProvider).periods(group);
});

String _nameKey(String value) {
  var key = value.trim().toLowerCase();
  const accents = {
    'à': 'a',
    'â': 'a',
    'ä': 'a',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'î': 'i',
    'ï': 'i',
    'ô': 'o',
    'ö': 'o',
    'ù': 'u',
    'û': 'u',
    'ü': 'u',
    'ç': 'c',
    'œ': 'oe',
    'æ': 'ae',
  };
  for (final entry in accents.entries) {
    key = key.replaceAll(entry.key, entry.value);
  }
  return key;
}

PreferredSizeWidget _financeAppBar(
  BuildContext context, {
  VoidCallback? onPeriods,
}) {
  const title = 'Finances du groupe';
  final style =
      Theme.of(context).appBarTheme.titleTextStyle ??
      Theme.of(context).textTheme.titleLarge!;
  final available = math.max<double>(
    48,
    MediaQuery.sizeOf(context).width -
        (Navigator.of(context).canPop() ? 56 : 0) -
        (onPeriods == null ? 0 : 48) -
        40,
  );
  final painter = TextPainter(
    text: TextSpan(text: title, style: style),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout(maxWidth: available);
  final height = math.max(kToolbarHeight, painter.height + 16);
  painter.dispose();
  return AppBar(
    toolbarHeight: height,
    title: DefaultTextStyle(
      style: style,
      overflow: TextOverflow.visible,
      child: const Text(title),
    ),
    actions: [
      if (onPeriods != null)
        IconButton(
          tooltip: 'Échéances du groupe',
          icon: const Icon(Remix.calendar_line),
          onPressed: onPeriods,
        ),
    ],
  );
}

class FinancesScreen extends ConsumerWidget {
  const FinancesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(activeTeamIdProvider);
    if (group == null) {
      return Scaffold(
        appBar: _financeAppBar(context),
        body: const Center(child: Text('Sélectionner un groupe')),
      );
    }
    return _FinancesGroupView(key: ValueKey(group), groupId: group);
  }
}

class _FinancesGroupView extends ConsumerStatefulWidget {
  const _FinancesGroupView({required this.groupId, super.key});
  final String groupId;
  @override
  ConsumerState<_FinancesGroupView> createState() => _FinancesScreenState();
}

class _FinancesScreenState extends ConsumerState<_FinancesGroupView> {
  FinancialMemberFilter _filter = FinancialMemberFilter.all;
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _createPeriod() async {
    if (!mounted ||
        ref.read(activeTeamIdProvider) != widget.groupId ||
        !ref.read(sharedServiceProvider).canWrite(widget.groupId, 'finance')) {
      return;
    }
    final container = ProviderScope.containerOf(context, listen: false);
    final group = container.read(activeTeamIdProvider);
    if (group == null) return;
    final date = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDate: DateTime.now(),
    );
    if (date == null || !mounted) return;
    final db = await container.read(sharedServiceProvider).database.database;
    final autoRef = await nextFreeOccurrenceReference(db, group, date);
    if (!mounted) return;
    final reference = TextEditingController(text: autoRef);
    final accepted = await showAppFormDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ajouter une échéance'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'La cotisation concerne tous les membres, même si le match est annulé.',
              style: TextStyle(color: ctx.colors.foreground400, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: reference,
              decoration: const InputDecoration(
                labelText: 'Référence commune',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Créer'),
          ),
        ],
      ),
    );
    final value = reference.text.trim();
    reference.dispose();
    if (accepted != true || value.isEmpty || !mounted) return;
    try {
      if (group != container.read(activeTeamIdProvider)) {
        throw StateError('Le groupe actif a changé.');
      }
      final id = await container
          .read(financeRepositoryProvider)
          .createPeriod(
            group,
            DateTime(date.year, date.month, date.day, 20),
            value,
          );
      container
        ..invalidate(financialPointsProvider)
        ..invalidate(financialTotalsProvider);
      if (mounted) unawaited(context.push('/seances/$id/finances'));
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Widget _detailRow(
    BuildContext context,
    String label,
    int value, {
    bool signed = false,
    Color? color,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final title = Text(
          label,
          style: TextStyle(color: context.colors.foreground400, fontSize: 13),
        );
        final amount = Text(
          '${financeMoney(value, signed: signed)} F',
          style: TextStyle(
            color: color ?? context.colors.foreground50,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        );
        if (constraints.maxWidth <
            440 * MediaQuery.textScalerOf(context).scale(14) / 14) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [title, const SizedBox(height: 4), amount],
          );
        }
        return Row(
          children: [
            Expanded(child: title),
            const SizedBox(width: 12),
            Flexible(child: amount),
          ],
        );
      },
    ),
  );

  Widget _sheetChanged(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Le groupe actif a changé.'),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    ),
  );

  Future<void> _memberDetail(Player player) async {
    if (!mounted ||
        ref.read(activeTeamIdProvider) != widget.groupId ||
        player.teamId != widget.groupId) {
      return;
    }
    final playerId = player.id;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.colors.background950,
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          if (!mounted ||
              sheetRef.watch(activeTeamIdProvider) != widget.groupId) {
            return _sheetChanged(ctx);
          }
          final reportAsync = sheetRef.watch(financialReportProvider);
          final playersAsync = sheetRef.watch(playersListProvider);
          if ((!reportAsync.isLoading && reportAsync.hasError) ||
              (!playersAsync.isLoading && playersAsync.hasError)) {
            return SafeArea(
              child: AppErrorState(
                message: 'Impossible de charger ce détail.',
                onRetry: () {
                  sheetRef
                    ..invalidate(financialPointsProvider)
                    ..invalidate(financialReportProvider)
                    ..invalidate(playersListProvider);
                },
              ),
            );
          }
          if (reportAsync.isLoading || playersAsync.isLoading) {
            return const SafeArea(
              child: Padding(
                padding: EdgeInsets.all(48),
                child: CircularProgressIndicator(),
              ),
            );
          }
          final report = reportAsync.value!;
          final player = playersAsync.value
              ?.where((p) => p.id == playerId && p.teamId == widget.groupId)
              .firstOrNull;
          if (player == null) {
            return const SafeArea(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text('Membre indisponible'),
              ),
            );
          }
          final position =
              report.members[playerId] ?? const MemberFinancialPosition();
          return SafeArea(
            child: SingleChildScrollView(
              key: const Key('finance_member_detail'),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    player.name,
                    style: TextStyle(
                      color: ctx.colors.foreground50,
                      fontSize: 20,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Situation au ${DateFormat('d MMM yyyy', 'fr_FR').format(report.asOf)}',
                    style: TextStyle(
                      color: ctx.colors.foreground400,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 20),
                  AppCard(
                    child: Column(
                      children: [
                        _detailRow(
                          ctx,
                          'Payé / crédits reportés',
                          position.paid,
                        ),
                        _detailRow(ctx, 'Total attendu', position.expected),
                        Divider(color: ctx.colors.background700),
                        _detailRow(
                          ctx,
                          'Écart global',
                          position.difference,
                          signed: true,
                        ),
                        _detailRow(
                          ctx,
                          'Reste à régler',
                          position.amountToSettle,
                          color: position.amountToSettle > 0
                              ? ctx.colors.danger
                              : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Cotisations',
                    style: TextStyle(
                      color: ctx.colors.foreground50,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppCard(
                    child: Column(
                      children: [
                        _detailRow(
                          ctx,
                          'Cotisations attendues',
                          position.contributionsExpected,
                        ),
                        _detailRow(
                          ctx,
                          'Cotisations versées',
                          position.contributionsPaid,
                        ),
                        if (position.openingContributionBalance != 0)
                          _detailRow(
                            ctx,
                            'Report initial',
                            position.openingContributionBalance,
                            signed: true,
                          ),
                        Divider(color: ctx.colors.background700),
                        _detailRow(
                          ctx,
                          position.contributionBalance >= 0
                              ? 'Avance disponible'
                              : 'Cotisations impayées',
                          position.contributionBalance >= 0
                              ? position.advance
                              : position.contributionDebt,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Pénalités',
                    style: TextStyle(
                      color: ctx.colors.foreground50,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppCard(
                    child: Column(
                      children: [
                        _detailRow(
                          ctx,
                          'Pénalités attribuées',
                          position.penaltiesExpected,
                        ),
                        if (position.openingPenaltyDebt != 0)
                          _detailRow(
                            ctx,
                            'Dette initiale',
                            position.openingPenaltyDebt,
                          ),
                        _detailRow(
                          ctx,
                          'Pénalités payées',
                          position.penaltiesPaid,
                        ),
                        Divider(color: ctx.colors.background700),
                        _detailRow(
                          ctx,
                          position.penaltyDebt < 0
                              ? 'Crédit de pénalités'
                              : 'Pénalités impayées',
                          position.penaltyDebt < 0
                              ? -position.penaltyDebt
                              : position.penaltyDebt,
                          color: position.penaltyDebt > 0
                              ? ctx.colors.danger
                              : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'L’avance de cotisation ne règle pas les pénalités.',
                    style: TextStyle(
                      color: ctx.colors.foreground400,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                  if (position.hasOpeningBalance)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Les reports initiaux sont inclus dans Payé ou Attendu. Ils ne sont pas de nouveaux encaissements.',
                        style: TextStyle(
                          color: ctx.colors.foreground400,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ),
                  if (!report.isComplete)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Certaines échéances restent à renseigner : ces montants sont provisoires.',
                        style: TextStyle(
                          color: ctx.colors.warning,
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _periods() async {
    if (!mounted || ref.read(activeTeamIdProvider) != widget.groupId) return;
    final group = widget.groupId;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.colors.background950,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(ctx).height * 0.75,
          child: Consumer(
            builder: (sheetContext, sheetRef, _) {
              if (!mounted || sheetRef.watch(activeTeamIdProvider) != group) {
                return _sheetChanged(sheetContext);
              }
              sheetRef
                ..watch(sharedStatusProvider)
                ..watch(sharedSyncStatusProvider(group));
              final writable = sheetRef
                  .watch(sharedServiceProvider)
                  .canWrite(group, 'finance');
              final reportAsync = sheetRef.watch(financialReportProvider);
              final report = !reportAsync.isLoading && !reportAsync.hasError
                  ? reportAsync.value
                  : null;
              final periods = sheetRef.watch(financialPeriodsProvider);
              void retryPeriods() {
                if (!mounted || sheetRef.read(activeTeamIdProvider) != group) {
                  return;
                }
                sheetRef
                  ..invalidate(financialPointsProvider)
                  ..invalidate(financialReportProvider)
                  ..invalidate(financialPeriodsProvider);
              }

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Échéances du groupe',
                            style: TextStyle(
                              color: ctx.colors.foreground50,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Fermer',
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Remix.close_line),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: !periods.isLoading && periods.hasError
                        ? AppErrorState(
                            message: 'Impossible de charger les échéances.',
                            onRetry: retryPeriods,
                          )
                        : reportAsync.isLoading
                        ? const Center(child: CircularProgressIndicator())
                        : reportAsync.hasError
                        ? AppErrorState(
                            message:
                                'Impossible de charger le bilan des échéances.',
                            onRetry: retryPeriods,
                          )
                        : periods.when(
                            skipLoadingOnRefresh: false,
                            skipLoadingOnReload: false,
                            loading: () => const Center(
                              child: CircularProgressIndicator(),
                            ),
                            error: (_, _) => AppErrorState(
                              message: 'Impossible de charger les échéances.',
                              onRetry: retryPeriods,
                            ),
                            data: (data) {
                              final entries = data.entries.toList()
                                ..sort(
                                  (a, b) => b.value.playedAt.compareTo(
                                    a.value.playedAt,
                                  ),
                                );
                              return ListView(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                children: [
                                  for (final pending
                                      in report?.pendingPeriods ??
                                          <PendingFinancialPeriod>[])
                                    ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        DateFormat(
                                          'd MMM yyyy',
                                          'fr_FR',
                                        ).format(pending.date),
                                        style: TextStyle(
                                          color: ctx.colors.foreground50,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      subtitle: Text(
                                        'Point financier à renseigner',
                                        style: TextStyle(
                                          color: ctx.colors.warning,
                                          fontSize: 12,
                                        ),
                                      ),
                                      trailing: const Icon(
                                        Remix.arrow_right_s_line,
                                      ),
                                      onTap: () =>
                                          _openPeriod(ctx, pending.sessionId),
                                    ),
                                  for (final entry in entries)
                                    ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: Text(
                                        DateFormat(
                                          'd MMM yyyy',
                                          'fr_FR',
                                        ).format(entry.value.playedAt),
                                        style: TextStyle(
                                          color: ctx.colors.foreground50,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      subtitle: Text(
                                        entry.value.cancelled
                                            ? 'Annulée · Cotisations dues'
                                            : 'Encaissé ${financeMoney(entry.value.received)} F · Dépensé ${financeMoney(entry.value.spent)} F',
                                        style: TextStyle(
                                          color: ctx.colors.foreground400,
                                          fontSize: 12,
                                        ),
                                      ),
                                      trailing: const Icon(
                                        Remix.arrow_right_s_line,
                                      ),
                                      onTap: () => _openPeriod(ctx, entry.key),
                                    ),
                                  if (entries.isEmpty &&
                                      (report?.pendingPeriods.isEmpty ?? true))
                                    Padding(
                                      padding: const EdgeInsets.all(24),
                                      child: Text(
                                        'Aucune échéance enregistrée.',
                                        style: TextStyle(
                                          color: ctx.colors.foreground400,
                                        ),
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                  ),
                  if (writable)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: PrimaryButton(
                        label: 'Nouvelle échéance',
                        icon: Remix.add_line,
                        onPressed: () {
                          Navigator.pop(ctx);
                          unawaited(_createPeriod());
                        },
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  void _openPeriod(BuildContext sheetContext, String id) {
    if (!mounted || ref.read(activeTeamIdProvider) != widget.groupId) return;
    Navigator.pop(sheetContext);
    unawaited(context.push('/seances/$id/finances'));
  }

  Future<void> _refresh() async {
    final container = ProviderScope.containerOf(context, listen: false);
    final group = container.read(activeTeamIdProvider);
    final shared = container.read(sharedServiceProvider);
    try {
      if (shared.connected && shared.groupId == group) {
        await shared.synchronize();
      }
      if (!mounted || container.read(activeTeamIdProvider) != group) return;
      container
        ..invalidate(financialPointsProvider)
        ..invalidate(playersListProvider)
        ..invalidate(financialReportProvider);
      await container.read(financialReportProvider.future);
    } on Object {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Actualisation impossible. Réessayez.')),
        );
      }
    }
  }

  Widget _content(FinancialReport report, List<Player> players) {
    final members =
        players
            .where(
              (player) =>
                  _nameKey('${player.name} ${player.nickname ?? ''}')
                      .contains(_nameKey(_query)) &&
                  _filter.matches(
                    report.members[player.id] ??
                        const MemberFinancialPosition(),
                    reportComplete: report.isComplete,
                  ),
            )
            .toList()
          ..sort((a, b) {
            final byName = _nameKey(a.name).compareTo(_nameKey(b.name));
            return byName != 0 ? byName : a.id.compareTo(b.id);
          });
    final labels = <FinancialMemberFilter, String>{
      FinancialMemberFilter.all: 'Tous',
      FinancialMemberFilter.toSettle: 'À régulariser',
      FinancialMemberFilter.upToDate: 'À jour',
      FinancialMemberFilter.inAdvance: 'En avance',
    };
    final header = <Widget>[
      AppCard(
        key: const Key('finance_cash_summary'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Remix.wallet_line,
                  color: context.colors.primary400,
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Caisse du groupe',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${financeMoney(report.cash)} F',
              key: const Key('finance_cash'),
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: report.cash < 0
                    ? context.colors.danger
                    : context.colors.primary400,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Au ${DateFormat('d MMM yyyy', 'fr_FR').format(report.asOf)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (report.openingDate != null)
              Text(
                'Depuis le ${DateFormat('d MMM yyyy', 'fr_FR').format(report.openingDate!)} · reports initiaux inclus',
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
      if (!report.isComplete) ...[
        const SizedBox(height: 16),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bilan à compléter',
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(color: context.colors.warning),
              ),
              const SizedBox(height: 6),
              Text(
                '${report.pendingPeriods.length} échéance(s) sans point financier. Les montants et statuts affichés sont provisoires.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              TextButton(
                onPressed: () => unawaited(_periods()),
                child: const Text('Voir les échéances'),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 24),
      Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Situation des membres',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text(
            '${players.length} membres',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      const SizedBox(height: 12),
      LayoutBuilder(
        builder: (context, constraints) => Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final candidate in FinancialMemberFilter.values)
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                child: Semantics(
                  key: Key('finance_filter_${candidate.name}'),
                  button: true,
                  selected: _filter == candidate,
                  child: OutlinedButton(
                    onPressed: () => setState(() => _filter = candidate),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      foregroundColor: _filter == candidate
                          ? context.colors.primary400
                          : context.colors.foreground200,
                      backgroundColor: _filter == candidate
                          ? context.colors.primary500.withValues(alpha: 0.12)
                          : context.colors.background900,
                      side: BorderSide(
                        color: _filter == candidate
                            ? context.colors.primary400
                            : context.colors.background700,
                      ),
                    ),
                    child: Text(
                      '${labels[candidate]} (${players.where((p) => candidate.matches(report.members[p.id] ?? const MemberFinancialPosition(), reportComplete: report.isComplete)).length})',
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Text(
        'Une avance de cotisation et une dette peuvent coexister : les filtres ne s’additionnent pas.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 16),
      LabeledField(
        label: 'Rechercher un membre',
        child: TextField(
          controller: _search,
          onChanged: (value) => setState(() => _query = value),
          decoration: InputDecoration(
            hintText: 'Nom ou surnom',
            prefixIcon: const Icon(Remix.search_line),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Effacer la recherche',
                    icon: const Icon(Remix.close_line),
                    onPressed: () {
                      _search.clear();
                      setState(() => _query = '');
                    },
                  ),
            filled: true,
            fillColor: context.colors.background900,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: context.colors.background700),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: context.colors.background700),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(
                color: context.colors.primary500,
                width: 2,
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Text(
        '${members.length} sur ${players.length} membres · montants en F',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      const SizedBox(height: 8),
      if (members.isEmpty)
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                players.isEmpty
                    ? 'Aucun membre dans ce groupe.'
                    : _query.isNotEmpty
                    ? 'Aucun membre ne correspond à cette recherche et à ce filtre.'
                    : 'Aucun membre pour ce filtre.',
              ),
              if (players.isNotEmpty)
                TextButton(
                  onPressed: () {
                    _search.clear();
                    setState(() {
                      _query = '';
                      _filter = FinancialMemberFilter.all;
                    });
                  },
                  child: const Text('Réinitialiser les filtres'),
                ),
            ],
          ),
        ),
    ];
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView.builder(
        key: const Key('finance_members_list'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        itemCount: header.length + members.length + 1,
        itemBuilder: (context, index) {
          if (index < header.length) return header[index];
          final memberIndex = index - header.length;
          if (memberIndex == members.length) {
            return const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text(
                'L’écart ne compense pas les deux comptes : une avance peut coexister avec des pénalités impayées.',
              ),
            );
          }
          final player = members[memberIndex];
          return Padding(
            padding: const EdgeInsets.only(top: 12),
            child: FinancialMemberCard(
              player: player,
              position:
                  report.members[player.id] ?? const MemberFinancialPosition(),
              complete: report.isComplete,
              onTap: () => unawaited(_memberDetail(player)),
            ),
          );
        },
      ),
    );
  }

  void _retryReport() {
    ref
      ..invalidate(financialPointsProvider)
      ..invalidate(financialReportProvider);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(sharedStatusProvider);
    final report = ref.watch(financialReportProvider);
    final players = ref.watch(playersListProvider);
    Widget body;
    if (!report.isLoading && (report.hasError || report.value == null)) {
      body = AppErrorState(
        message: 'Impossible de charger les soldes.',
        onRetry: _retryReport,
      );
    } else if (!players.isLoading &&
        (players.hasError || players.value == null)) {
      body = AppErrorState(
        message: 'Impossible de charger les membres.',
        onRetry: () => ref.invalidate(playersListProvider),
      );
    } else if (report.isLoading || players.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = _content(
        report.value!,
        players.value!.where((p) => p.teamId == widget.groupId).toList(),
      );
    }
    return Scaffold(
      backgroundColor: context.colors.background950,
      appBar: _financeAppBar(context, onPeriods: () => unawaited(_periods())),
      body: body,
    );
  }
}
