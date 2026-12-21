import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/player_sort.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/player_avatar.dart';
import '../../../core/widgets/primary_button.dart';
import '../../players/application/players_provider.dart';
import '../../players/domain/player.dart';
import '../../players/presentation/new_player_bottom_sheet.dart';
import '../../settings/application/settings_provider.dart';
import '../../shared/application/shared_providers.dart';
import '../../team/application/team_provider.dart';
import '../application/session_preparation_provider.dart';
import '../application/sessions_provider.dart';
import '../domain/session.dart';
import '../domain/session_preparation.dart';
import '../domain/session_team_names.dart';
import '../domain/team_appearance.dart';
import 'team_appearance_editor.dart';

class NewSessionScreen extends ConsumerWidget {
  const NewSessionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      _NewSessionForm(key: ValueKey(ref.watch(activeTeamIdProvider)));
}

class _NewSessionForm extends ConsumerStatefulWidget {
  const _NewSessionForm({super.key});

  @override
  ConsumerState<_NewSessionForm> createState() => _NewSessionScreenState();
}

class _NewSessionScreenState extends ConsumerState<_NewSessionForm> {
  int _currentStep = 1;

  // Step 1 State: Date, Time & Options
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  SessionType _sessionType = SessionType.classic2;
  bool _isRanked = true;
  bool _allowUnevenTeams = false;

  // Step 2 State: Player team assignments (playerId -> 'A' or 'B')
  final Set<String> _selectedPlayerIds = {};
  final Map<String, String> _playerTeamAssignments = {};
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  String _searchQuery = '';
  bool _isSubmitting = false;
  final Map<String, String> _teamNames = drawSessionTeamNames(
    SessionType.tournament3,
  );
  final Map<String, int> _teamColors = {};

  bool _rosterDecisionOpen = false;

  @override
  void initState() {
    super.initState();
    final now = ref.read(preparationClockProvider)();
    _selectedDate = now;
    _selectedTime = TimeOfDay.fromDateTime(now);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_currentStep == 1) {
      setState(() => _currentStep = 2);
    } else {
      unawaited(_startSession());
    }
  }

  Future<bool> _onWillPop() async {
    if (_currentStep > 1) {
      setState(() => _currentStep--);
      return false;
    }
    if (_selectedPlayerIds.isNotEmpty) {
      final shouldPop = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Abandonner la création ?'),
          content: const Text(
            'Les joueurs sélectionnés et les équipes assignées seront perdus.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Continuer la saisie'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Abandonner'),
            ),
          ],
        ),
      );
      return shouldPop == true;
    }
    return true;
  }

  Future<void> _prevStep() async {
    final shouldPop = await _onWillPop();
    if (shouldPop && mounted) {
      context.pop();
    }
  }

  Future<void> _startSession() async {
    if (_isSubmitting || !ref.read(canWriteProvider('sport'))) return;
    final appearanceError = teamAppearanceError(
      _sessionType,
      _teamNames,
      _teamColors,
    );
    if (appearanceError != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(appearanceError)));
      return;
    }
    final minPlayers = ref.read(minPlayersPerSessionProvider);
    if (_selectedPlayerIds.length < minPlayers) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sélectionnez au moins $minPlayers joueurs pour débuter la séance (défini dans les réglages).',
          ),
        ),
      );
      return;
    }

    final countA = _playerTeamAssignments.values.where((v) => v == 'A').length;
    final countB = _playerTeamAssignments.values.where((v) => v == 'B').length;
    final countC = _playerTeamAssignments.values.where((v) => v == 'C').length;

    final totalAssigned = _sessionType == SessionType.tournament3
        ? countA + countB + countC
        : countA + countB;

    if (totalAssigned != _selectedPlayerIds.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _sessionType == SessionType.tournament3
                ? "Tous les joueurs présents doivent être assignés à l'équipe A, B ou C."
                : "Tous les joueurs présents doivent être assignés à l'équipe A ou B.",
          ),
        ),
      );
      return;
    }

    if (!_allowUnevenTeams) {
      if (_sessionType == SessionType.tournament3) {
        final counts = [countA, countB, countC];
        final maxCount = counts.reduce((a, b) => a > b ? a : b);
        final minCount = counts.reduce((a, b) => a < b ? a : b);
        if (maxCount - minCount > 1) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                "L'écart d'effectif entre les 3 équipes ne peut dépasser 1 (activez l'option sinon).",
              ),
            ),
          );
          return;
        }
      } else {
        if ((countA - countB).abs() > 1) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                "L'écart d'effectif entre les équipes ne peut dépasser 1 (activez l'option sinon).",
              ),
            ),
          );
          return;
        }
      }
    }

    setState(() => _isSubmitting = true);

    try {
      final playedAt = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      final activeDraft = ref.read(activeDraftSessionProvider).value;
      final startImmediately = activeDraft == null;
      final drawPoints = ref.read(tournamentDrawPointsProvider);

      final autoRef =
          ref.read(nextSessionReferenceProvider(_selectedDate)).value ??
          await ref.read(nextSessionReferenceProvider(_selectedDate).future);
      final reference = (autoRef ?? '').trim();

      final sessionId = await ref
          .read(sessionsControllerProvider)
          .createDraftSession(
            playedAt: playedAt,
            isRanked: _isRanked,
            sessionType: _sessionType,
            drawPoints: drawPoints,
            allowUnevenTeams: _allowUnevenTeams,
            playerTeamAssignments: _playerTeamAssignments,
            startImmediately: startImmediately,
            teamNames: {
              for (final key in [
                'A',
                'B',
                if (_sessionType == SessionType.tournament3) 'C',
              ])
                key: _teamNames[key]!,
            },
            teamColors: _teamColors,
            occurrenceId: reference.isEmpty ? null : reference,
          );

      if (mounted) {
        if (!startImmediately) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Séance enregistrée en brouillon. Clôturez ou supprimez la séance en cours pour débuter celle-ci.',
              ),
            ),
          );
        }
        context.go('/seances');
        unawaited(context.push('/seances/$sessionId'));
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de la création de la séance: $e'),
          ),
        );
      }
    }
  }

  Future<void> _pickDate() async {
    final colors = context.colors;
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(
        _selectedDate.year < 2020 ? _selectedDate.year : 2020,
      ),
      lastDate: DateTime(
        _selectedDate.year > 2030 ? _selectedDate.year : 2030,
        12,
        31,
      ),
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: Theme.of(ctx).colorScheme.copyWith(
              primary: colors.primary500,
              onPrimary: Theme.of(ctx).colorScheme.onPrimary,
              surface: colors.background800,
              onSurface: colors.foreground50,
            ),
          ),
          child: child!,
        );
      },
    );
    if (date != null && mounted) {
      setState(() => _selectedDate = date);
    }
  }

  Future<void> _pickTime() async {
    final colors = context.colors;
    final time = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: Theme.of(ctx).colorScheme.copyWith(
              primary: colors.primary500,
              onPrimary: Theme.of(ctx).colorScheme.onPrimary,
              surface: colors.background800,
              onSurface: colors.foreground50,
            ),
          ),
          child: child!,
        );
      },
    );
    if (time != null && mounted) {
      setState(() => _selectedTime = time);
    }
  }

  void _setToNow() {
    setState(() {
      final now = ref.read(preparationClockProvider)();
      _selectedDate = now;
      _selectedTime = TimeOfDay.fromDateTime(now);
    });
  }

  @override
  Widget build(BuildContext context) {
    // Pre-warm the next reference provider for the selected date
    ref.watch(nextSessionReferenceProvider(_selectedDate));

    final writable = ref.watch(canWriteProvider('sport'));
    final scrollChrome =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.viewInsetsOf(context).bottom > 0 ||
        MediaQuery.textScalerOf(context).scale(16) > 20;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final shouldPop = await _onWillPop();
        if (shouldPop && context.mounted) {
          context.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Remix.arrow_left_line),
            tooltip: 'Retour',
            onPressed: () => unawaited(_prevStep()),
          ),
          title: const Text('Nouvelle séance'),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: !writable
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Consultation uniquement. Le rôle Admin, Président, Vice-président, SG ou SGA et une connexion valide sont requis pour gérer les séances du groupe partagé.',
                      ),
                    ),
                  )
                : Column(
                    children: [
                      if (!scrollChrome) ...[
                        const SizedBox(height: 16),
                        _buildStepper(),
                        const SizedBox(height: 24),
                      ],
                      Expanded(
                        key: const ValueKey('session-scroll-content'),
                        child: scrollChrome
                            ? ListView(
                                key: ValueKey('session-step-$_currentStep'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                children: [
                                  // Keep the content indices stable when the keyboard opens.
                                  const SizedBox(height: 16),
                                  _buildStepper(),
                                  const SizedBox(height: 24),
                                  if (_currentStep == 1) _buildStep1(),
                                  if (_currentStep == 2) _buildStep2(),
                                  _buildBottomBar(),
                                ],
                              )
                            : _currentStep == 1
                            ? ListView(
                                key: const ValueKey('session-step-1'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                children: [_buildStep1()],
                              )
                            : _buildStep2Sticky(),
                      ),
                      if (!scrollChrome) _buildBottomBar(),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepper() {
    final screenWidth = MediaQuery.sizeOf(context).width;
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: 8,
      spacing: 12,
      children: [
        _buildStepCircle(1, 'Date & Options', _currentStep >= 1),
        if (screenWidth >= 350 &&
            MediaQuery.textScalerOf(context).scale(13) <= 17)
          Container(
            width: screenWidth >= 400 ? 48 : 28,
            height: 2,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            color: _currentStep >= 2
                ? context.colors.primary500
                : context.colors.background700,
          ),
        _buildStepCircle(2, 'Composition', _currentStep >= 2),
      ],
    );
  }

  Widget _buildStepCircle(int step, String label, bool isActive) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: MediaQuery.textScalerOf(context).scale(28),
          height: MediaQuery.textScalerOf(context).scale(28),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isActive
                ? context.colors.primary500
                : context.colors.background800,
            shape: BoxShape.circle,
            border: Border.all(
              color: isActive
                  ? context.colors.primary500
                  : context.colors.foreground600,
            ),
          ),
          child: Text(
            '$step',
            style: TextStyle(
              color: isActive
                  ? context.colors.background950
                  : context.colors.foreground500,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              color: isActive
                  ? context.colors.foreground50
                  : context.colors.foreground500,
              fontSize: 13,
              fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomBar() {
    final previous = OutlinedButton.icon(
      icon: const Icon(Remix.arrow_left_line, size: 18),
      label: const Text('Précédent'),
      onPressed: _isSubmitting ? null : _prevStep,
      style: OutlinedButton.styleFrom(
        foregroundColor: context.colors.foreground300,
        side: BorderSide(color: context.colors.background700),
        padding: const EdgeInsets.symmetric(vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
    final primary = Builder(
      builder: (context) {
        final activeDraft = ref.watch(activeDraftSessionProvider).value;
        String label = 'Continuer';
        IconData icon = Remix.arrow_right_line;
        if (_currentStep == 2) {
          if (activeDraft != null) {
            label = 'Enregistrer en brouillon';
            icon = Remix.file_list_line;
          } else {
            label = 'Débuter la séance';
            icon = Remix.play_fill;
          }
        }
        return PrimaryButton(
          label: label,
          icon: icon,
          onPressed:
              _isSubmitting ||
                  (_currentStep == 2 &&
                      teamAppearanceError(
                            _sessionType,
                            _teamNames,
                            _teamColors,
                          ) !=
                          null)
              ? null
              : _nextStep,
        );
      },
    );
    final stackActions =
        MediaQuery.sizeOf(context).width < 360 ||
        MediaQuery.textScalerOf(context).scale(16) > 20;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.background950,
        border: Border(top: BorderSide(color: context.colors.background800)),
      ),
      child: SafeArea(
        top: false,
        child: stackActions
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_currentStep > 1) ...[
                    previous,
                    const SizedBox(height: 12),
                  ],
                  primary,
                ],
              )
            : Row(
                children: [
                  if (_currentStep > 1) ...[
                    Expanded(child: previous),
                    const SizedBox(width: 12),
                  ],
                  Expanded(flex: 2, child: primary),
                ],
              ),
      ),
    );
  }

  Widget _buildStep1() {
    final dateFormat = DateFormat('dd/MM/yyyy');
    final formattedDate = dateFormat.format(_selectedDate);
    final formattedTime = _selectedTime.format(context);
    final summaryFormat = DateFormat('EEE d MMM yyyy', 'fr_FR');
    final summaryText =
        '${summaryFormat.format(_selectedDate)} · $formattedTime';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Quand joue-t-on ?',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Text(
          "Définissez la date, l'heure et les paramètres de la séance.",
          style: TextStyle(color: context.colors.foreground400),
        ),
        const SizedBox(height: 20),
        AppCard(
          key: const ValueKey('preparation-date-card'),
          child: Column(
            children: [
              _buildInputField(
                'Date',
                formattedDate,
                Remix.calendar_line,
                _pickDate,
              ),
              const SizedBox(height: 16),
              _buildInputField(
                'Heure',
                formattedTime,
                Remix.time_line,
                _pickTime,
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final label in ['Maintenant', 'Aujourd’hui', 'Demain'])
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          foregroundColor: context.colors.foreground50,
                          side: BorderSide(color: context.colors.background700),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                        ),
                        onPressed: _isSubmitting
                            ? null
                            : () {
                                if (label == 'Maintenant') {
                                  _setToNow();
                                  return;
                                }
                                setState(
                                  () => _selectedDate = preparationDay(
                                    ref.read(preparationClockProvider)(),
                                    tomorrow: label == 'Demain',
                                  ),
                                );
                              },
                        child: Text(label),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text('Aujourd’hui et Demain conservent l’heure choisie.'),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.colors.primary500.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: context.colors.primary500.withValues(alpha: 0.2),
            ),
          ),
          child: Center(
            child: Text(
              summaryText,
              style: TextStyle(
                color: context.colors.primary500,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Format & Options de la séance',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Remix.layout_masonry_line,
                    color: context.colors.primary500,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Format de jeu',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SegmentedButton<SessionType>(
                direction:
                    MediaQuery.sizeOf(context).width < 600 ||
                        MediaQuery.textScalerOf(context).scale(14) > 18
                    ? Axis.vertical
                    : Axis.horizontal,
                segments: const [
                  ButtonSegment(
                    value: SessionType.classic2,
                    label: Text('Match (2 équipes)'),
                    icon: Icon(Remix.team_line, size: 16),
                  ),
                  ButtonSegment(
                    value: SessionType.tournament3,
                    label: Text('Tournoi (3 équipes)'),
                    icon: Icon(Remix.trophy_line, size: 16),
                  ),
                ],
                selected: {_sessionType},
                onSelectionChanged: (newSelection) {
                  setState(() {
                    _sessionType = newSelection.first;
                    _playerTeamAssignments.clear();
                  });
                },
                style: SegmentedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  selectedBackgroundColor: context.colors.primary500.withValues(
                    alpha: .15,
                  ),
                  selectedForegroundColor: context.colors.foreground50,
                  backgroundColor: context.colors.background900,
                  foregroundColor: context.colors.foreground400,
                  textStyle: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(height: 1.5),
                ),
              ),
              Divider(color: context.colors.background700, height: 24),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: context.colors.primary500,
                title: const Text(
                  'Match classé',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Compte pour le classement général et les statistiques.',
                  style: TextStyle(
                    color: context.colors.foreground400,
                    fontSize: 13,
                  ),
                ),
                value: _isRanked,
                onChanged: (val) => setState(() => _isRanked = val),
              ),
              Divider(color: context.colors.background700, height: 24),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: context.colors.primary500,
                title: const Text(
                  'Autoriser équipes inégales',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Autorise un écart supérieur à 1 joueur entre A et B.',
                  style: TextStyle(
                    color: context.colors.foreground400,
                    fontSize: 13,
                  ),
                ),
                value: _allowUnevenTeams,
                onChanged: (val) => setState(() => _allowUnevenTeams = val),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInputField(
    String label,
    String value,
    IconData icon, [
    VoidCallback? onTap,
  ]) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked =
              constraints.maxWidth < 400 &&
              MediaQuery.textScalerOf(context).scale(14) > 17;
          final name = Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(fontWeight: FontWeight.w500, height: 1.5),
          );
          final field = Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: context.colors.background800,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.colors.background700),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value,
                    style: Theme.of(context).textTheme.bodyMedium
                        ?.copyWith(fontSize: 15, height: 1.5),
                  ),
                ),
                const SizedBox(width: 8),
                Icon(icon, color: context.colors.foreground500, size: 18),
              ],
            ),
          );
          if (stacked) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [name, const SizedBox(height: 8), field],
            );
          }
          return Row(
            children: [
              Expanded(child: name),
              const SizedBox(width: 12),
              Expanded(flex: 2, child: field),
            ],
          );
        },
      ),
    ),
  );

  Widget _buildEmptyRoster() {
    return AppCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Remix.group_line,
              size: 64,
              color: context.colors.primary500.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              "Il n'y a pas encore de joueurs dans l'effectif",
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.colors.foreground300,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 24),
            if (ref.watch(canWriteProvider('members')))
              PrimaryButton(
                label: 'Ajouter un joueur',
                icon: Remix.user_add_line,
                onPressed: () {
                  unawaited(
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (context) => const NewPlayerBottomSheet(),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptySearchIndicator() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 24),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: context.colors.background900,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.colors.background700),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Remix.user_search_line,
              size: 40,
              color: context.colors.foreground500,
            ),
            const SizedBox(height: 12),
            Text(
              'Aucun joueur ne correspond à « $_searchQuery »',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.colors.foreground300,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Remix.close_line, size: 16),
              label: const Text('Effacer la recherche'),
              style: OutlinedButton.styleFrom(
                foregroundColor: context.colors.foreground200,
                side: BorderSide(color: context.colors.background700),
              ),
              onPressed: () {
                setState(() {
                  _searchController.clear();
                  _searchQuery = '';
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  Object get _preparationScope {
    final service = ref.read(sharedServiceProvider);
    return (
      ref.read(activeTeamIdProvider),
      service,
      service.identity,
      service.baseUrl,
      service.groupId,
      service.accountId,
      service.token,
    );
  }

  void _rosterNotice(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _restorePrevious(PreviousRoster source) async {
    if (_rosterDecisionOpen ||
        _isSubmitting ||
        !ref.read(canWriteProvider('sport'))) {
      return;
    }
    final scope = _preparationScope;
    final selected = Set<String>.of(_selectedPlayerIds);
    if (setEquals(selected, source.playerIds)) {
      _rosterNotice('Effectif déjà sélectionné.');
      return;
    }
    setState(() => _rosterDecisionOpen = true);
    try {
      if (selected.isNotEmpty) {
        var decided = false;
        void decide(BuildContext dialog, bool accept) {
          if (decided || !dialog.mounted) {
            return;
          }
          decided = true;
          Navigator.pop(dialog, accept);
        }

        final accepted = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            scrollable: true,
            insetPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 24,
            ),
            titlePadding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            actionsPadding: const EdgeInsets.all(16),
            title: const Text('Remplacer les présents ?'),
            content: Text(
              'Reprendre ${source.playerIds.length} ${source.playerIds.length == 1 ? 'joueur' : 'joueurs'} de la dernière séance clôturée ? Les affectations des joueurs conservés restent inchangées. Les autres joueurs seront retirés.',
            ),
            actions: [
              TextButton(
                onPressed: () => decide(dialog, false),
                child: const Text('Annuler'),
              ),
              TextButton(
                onPressed: () => decide(dialog, true),
                child: const Text('Remplacer'),
              ),
            ],
          ),
        );
        if (accepted != true) return;
      }
      if (!mounted) return;
      final current = ref.read(previousRosterProvider);
      final roster = current.value;
      if (scope != _preparationScope ||
          !ref.read(canWriteProvider('sport')) ||
          current.isLoading ||
          current.hasError ||
          roster == null ||
          roster.sessionId != source.sessionId ||
          roster.playedAt != source.playedAt ||
          !setEquals(roster.playerIds, source.playerIds) ||
          !setEquals(selected, _selectedPlayerIds)) {
        _rosterNotice('La préparation a changé. Réessayez.');
        return;
      }
      setState(() {
        _selectedPlayerIds
          ..clear()
          ..addAll(roster.playerIds);
        _playerTeamAssignments.removeWhere(
          (id, team) => !roster.playerIds.contains(id),
        );
      });
    } finally {
      if (mounted) setState(() => _rosterDecisionOpen = false);
    }
  }

  Widget _buildPreviousRosterCard() {
    final previous = ref.watch(previousRosterProvider);
    return AppCard(
      key: const ValueKey('preparation-roster-card'),
      child: previous.when(
        skipLoadingOnRefresh: false,
        loading: () => const Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Chargement de l’effectif précédent…'),
            SizedBox(height: 8),
            LinearProgressIndicator(),
          ],
        ),
        error: (error, stack) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Impossible de charger l’effectif précédent.'),
            TextButton(
              onPressed: () => ref
                ..invalidate(allSessionsProvider)
                ..invalidate(playersListProvider)
                ..invalidate(previousRosterProvider),
              child: const Text('Réessayer la reprise'),
            ),
          ],
        ),
        data: (roster) {
          if (roster == null) {
            return const Text('Aucune séance clôturée à reprendre.');
          }
          if (roster.playerIds.isEmpty) {
            return const Text(
              'Aucun joueur actif de cette séance à reprendre.',
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Dernière séance clôturée · ${DateFormat('EEE d MMM yyyy', 'fr_FR').format(roster.playedAt)}',
                style: TextStyle(
                  color: context.colors.foreground400,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
                onPressed: _rosterDecisionOpen || _isSubmitting
                    ? null
                    : () => _restorePrevious(roster),
                child: Text(
                  roster.playerIds.length == 1
                      ? 'Reprendre 1 joueur'
                      : 'Reprendre les ${roster.playerIds.length} joueurs',
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'La recherche ne limite pas la reprise. Les anciennes équipes ne sont pas copiées.',
                style: TextStyle(height: 1.5),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStep2TopSection(
    int minPlayers,
    Session? activeDraft,
    List<Player> activePlayers,
  ) {
    final countA = _playerTeamAssignments.values.where((v) => v == 'A').length;
    final countB = _playerTeamAssignments.values.where((v) => v == 'B').length;
    final countC = _playerTeamAssignments.values.where((v) => v == 'C').length;
    final totalAssignedCount = _sessionType == SessionType.tournament3
        ? (countA + countB + countC)
        : (countA + countB);
    final unassignedCount = _selectedPlayerIds.length - totalAssignedCount;
    final isTournament = _sessionType == SessionType.tournament3;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Composition des équipes',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        Text(
          _sessionType == SessionType.tournament3
              ? "Sélectionnez les joueurs présents et assignez-les à l'équipe A, B ou C."
              : "Sélectionnez les joueurs présents (minimum $minPlayers) et assignez-les à l'équipe A ou B.",
          style: TextStyle(color: context.colors.foreground400),
        ),
        const SizedBox(height: 16),
        _buildPreviousRosterCard(),
        const SizedBox(height: 16),
        if (_sessionType == SessionType.classic2 &&
            _selectedPlayerIds.length >= 15) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: context.colors.primary500.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: context.colors.primary500.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Remix.trophy_line,
                  color: context.colors.primary500,
                  size: 22,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_selectedPlayerIds.length} joueurs présents',
                        style: TextStyle(
                          color: context.colors.foreground50,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Format tournoi à 3 équipes recommandé !',
                        style: TextStyle(
                          color: context.colors.foreground300,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton.tonal(
                  onPressed: () {
                    setState(() {
                      _sessionType = SessionType.tournament3;
                      _playerTeamAssignments.clear();
                    });
                  },
                  child: const Text('Passer en 3 équipes'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (activeDraft != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.colors.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: context.colors.warning.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Remix.information_line,
                  color: context.colors.warning,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Une séance est déjà en cours. Cette séance sera sauvegardée en brouillon.',
                    style: TextStyle(
                      color: context.colors.warning,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        Row(
          children: [
            Expanded(
              child: _buildTeamCounterBadge(
                context: context,
                label: isTournament ? 'Éq. A: $countA' : 'Équipe A: $countA',
                color: context.colors.accent500,
                textColor: context.colors.accent400,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _buildTeamCounterBadge(
                context: context,
                label: isTournament ? 'Éq. B: $countB' : 'Équipe B: $countB',
                color: context.colors.secondary500,
                textColor: context.colors.secondary400,
              ),
            ),
            if (isTournament) ...[
              const SizedBox(width: 6),
              Expanded(
                child: _buildTeamCounterBadge(
                  context: context,
                  label: 'Éq. C: $countC',
                  color: context.colors.primary500,
                  textColor: context.colors.primary400,
                ),
              ),
            ],
            if (unassignedCount > 0) ...[
              const SizedBox(width: 6),
              Expanded(
                child: _buildTeamCounterBadge(
                  context: context,
                  label: isTournament
                      ? 'Reste: $unassignedCount'
                      : 'À placer: $unassignedCount',
                  color: context.colors.warning,
                  textColor: context.colors.warning,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            if (_selectedPlayerIds.isNotEmpty)
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Remix.shuffle_line, size: 16),
                  label: const Text('Tirer au sort'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: context.colors.primary400,
                    backgroundColor: context.colors.background900,
                    side: BorderSide(
                      color: context.colors.primary500.withValues(alpha: 0.45),
                    ),
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                      horizontal: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () {
                    setState(() {
                      final selected = _selectedPlayerIds.toList()..shuffle();
                      _playerTeamAssignments.clear();
                      for (int i = 0; i < selected.length; i++) {
                        if (_sessionType == SessionType.tournament3) {
                          _playerTeamAssignments[selected[i]] = const [
                            'A',
                            'B',
                            'C',
                          ][i % 3];
                        } else {
                          _playerTeamAssignments[selected[i]] = i.isEven
                              ? 'A'
                              : 'B';
                        }
                      }
                    });
                  },
                ),
              ),
            if (_playerTeamAssignments.isNotEmpty) ...[
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  color: context.colors.background900,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: context.colors.background700),
                ),
                child: IconButton(
                  icon: const Icon(Remix.refresh_line, size: 20),
                  tooltip: 'Réinitialiser les équipes',
                  color: context.colors.foreground400,
                  onPressed: () => setState(_playerTeamAssignments.clear),
                ),
              ),
            ],
            if (_selectedPlayerIds.isNotEmpty &&
                ref.watch(canWriteProvider('members')))
              const SizedBox(width: 8),
            if (ref.watch(canWriteProvider('members')))
              if (_selectedPlayerIds.isEmpty)
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Remix.user_add_line, size: 18),
                    label: const Text(
                      'Nouveau joueur',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: context.colors.primary400,
                      backgroundColor: context.colors.background900,
                      side: BorderSide(
                        color: context.colors.primary500.withValues(alpha: 0.4),
                      ),
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 16,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      unawaited(
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (context) => const NewPlayerBottomSheet(),
                        ),
                      );
                    },
                  ),
                )
              else
                Container(
                  decoration: BoxDecoration(
                    color: context.colors.background900,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: context.colors.primary500.withValues(alpha: 0.4),
                    ),
                  ),
                  child: IconButton(
                    icon: const Icon(Remix.user_add_line, size: 20),
                    tooltip: 'Nouveau joueur',
                    color: context.colors.primary500,
                    onPressed: () {
                      unawaited(
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (context) => const NewPlayerBottomSheet(),
                        ),
                      );
                    },
                  ),
                ),
          ],
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  Widget _buildSearchAndPresenceSection(
    List<Player> activePlayers,
    List<Player> filteredPlayers,
    bool isSearching,
  ) {
    final allSelected =
        activePlayers.isNotEmpty &&
        activePlayers.every((p) => _selectedPlayerIds.contains(p.id));
    final allFilteredSelected =
        filteredPlayers.isNotEmpty &&
        filteredPlayers.every((p) => _selectedPlayerIds.contains(p.id));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 8),
        ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'Rechercher un joueur',
              style: TextStyle(
                color: context.colors.foreground300,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        Semantics(
          label: 'Rechercher un joueur',
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            style: TextStyle(color: context.colors.foreground50, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Nom ou surnom',
              hintStyle: TextStyle(
                color: context.colors.foreground500,
                fontSize: 14,
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 40,
                minHeight: 48,
              ),
              prefixIcon: Icon(
                Remix.search_line,
                size: 18,
                color: context.colors.foreground400,
              ),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Remix.close_circle_fill, size: 18),
                      color: context.colors.foreground500,
                      tooltip: 'Effacer la recherche',
                      onPressed: () {
                        setState(() {
                          _searchController.clear();
                          _searchQuery = '';
                        });
                      },
                    )
                  : null,
              filled: true,
              fillColor: context.colors.background900,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: context.colors.background700),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: context.colors.background700),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: context.colors.primary500,
                  width: 1.5,
                ),
              ),
            ),
            onChanged: (val) => setState(() => _searchQuery = val),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 4,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Remix.user_follow_line,
                  size: 16,
                  color: context.colors.primary400,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    isSearching
                        ? '${filteredPlayers.where((p) => _selectedPlayerIds.contains(p.id)).length}/${filteredPlayers.length} affichés présents (${_selectedPlayerIds.length} au total)'
                        : '${_selectedPlayerIds.length}/${activePlayers.length} présents',
                    style: TextStyle(
                      color: context.colors.foreground300,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            TextButton.icon(
              icon: Icon(
                (isSearching ? allFilteredSelected : allSelected)
                    ? Remix.checkbox_blank_circle_line
                    : Remix.checkbox_circle_line,
                size: 16,
              ),
              label: Text(
                (isSearching ? allFilteredSelected : allSelected)
                    ? 'Tout décocher'
                    : 'Tout cocher',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              style: TextButton.styleFrom(
                foregroundColor:
                    (isSearching ? allFilteredSelected : allSelected)
                    ? context.colors.foreground400
                    : context.colors.primary400,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () {
                setState(() {
                  if (isSearching) {
                    if (allFilteredSelected) {
                      for (final p in filteredPlayers) {
                        _selectedPlayerIds.remove(p.id);
                        _playerTeamAssignments.remove(p.id);
                      }
                    } else {
                      for (final p in filteredPlayers) {
                        _selectedPlayerIds.add(p.id);
                      }
                    }
                  } else {
                    if (allSelected) {
                      _selectedPlayerIds.clear();
                      _playerTeamAssignments.clear();
                    } else {
                      _selectedPlayerIds.addAll(activePlayers.map((p) => p.id));
                    }
                  }
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
      ],
    );
  }

  Widget _buildStep2() {
    final playersAsync = ref.watch(playersListProvider);
    final minPlayers = ref.watch(minPlayersPerSessionProvider);
    final activeDraft = ref.watch(activeDraftSessionProvider).value;

    return playersAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Erreur: $err')),
      data: (players) {
        final activePlayers =
            players
                .where(
                  (p) =>
                      p.isActive && p.teamId == ref.read(activeTeamIdProvider),
                )
                .toList()
              ..sort(comparePlayersAlphabetically);

        if (activePlayers.isEmpty) {
          return _buildEmptyRoster();
        }

        final isSearching = _searchQuery.trim().isNotEmpty;
        final filteredPlayers = !isSearching
            ? activePlayers
            : activePlayers.where((p) {
                final query = _searchQuery.trim().toLowerCase();
                final matchName = p.name.toLowerCase().contains(query);
                final matchNickname =
                    p.nickname?.toLowerCase().contains(query) ?? false;
                return matchName || matchNickname;
              }).toList();
        sortPlayersSelectedFirst(
          filteredPlayers,
          selectedIds: _selectedPlayerIds,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildStep2TopSection(minPlayers, activeDraft, activePlayers),
            _buildSearchAndPresenceSection(
              activePlayers,
              filteredPlayers,
              isSearching,
            ),
            if (filteredPlayers.isEmpty)
              _buildEmptySearchIndicator()
            else
              for (final player in filteredPlayers)
                _buildPlayerItem(
                  context,
                  player,
                  _selectedPlayerIds.contains(player.id),
                  _playerTeamAssignments[player.id],
                ),
            if (_playerTeamAssignments.isNotEmpty &&
                _playerTeamAssignments.length == _selectedPlayerIds.length) ...[
              const SizedBox(height: 16),
              TeamAppearanceEditor(
                editableNames: false,
                type: _sessionType,
                names: _teamNames,
                colors: _teamColors,
                onNameChanged: (team, name) =>
                    setState(() => _teamNames[teamKey(team)] = name),
                onColorChanged: (team, color) =>
                    setState(() => _teamColors[teamKey(team)] = color),
                onReset: (team) => setState(() {
                  _teamColors.remove(teamKey(team));
                }),
              ),
              const SizedBox(height: 16),
            ],
          ],
        );
      },
    );
  }

  Widget _buildStep2Sticky() {
    final playersAsync = ref.watch(playersListProvider);
    final minPlayers = ref.watch(minPlayersPerSessionProvider);
    final activeDraft = ref.watch(activeDraftSessionProvider).value;

    return playersAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => Center(child: Text('Erreur: $err')),
      data: (players) {
        final activePlayers =
            players
                .where(
                  (p) =>
                      p.isActive && p.teamId == ref.read(activeTeamIdProvider),
                )
                .toList()
              ..sort(comparePlayersAlphabetically);

        if (activePlayers.isEmpty) {
          return ListView(
            key: const ValueKey('session-step-2'),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [_buildEmptyRoster()],
          );
        }

        final isSearching = _searchQuery.trim().isNotEmpty;
        final filteredPlayers = !isSearching
            ? activePlayers
            : activePlayers.where((p) {
                final query = _searchQuery.trim().toLowerCase();
                final matchName = p.name.toLowerCase().contains(query);
                final matchNickname =
                    p.nickname?.toLowerCase().contains(query) ?? false;
                return matchName || matchNickname;
              }).toList();
        sortPlayersSelectedFirst(
          filteredPlayers,
          selectedIds: _selectedPlayerIds,
        );

        final textScaler = MediaQuery.textScalerOf(context);
        final isNarrow = MediaQuery.sizeOf(context).width < 360;
        final isLargeText = textScaler.scale(13) > 17;
        final isMultiLinePresence = isNarrow || isLargeText || isSearching;

        final labelHeight = textScaler.scale(13) * 1.4 + 6;
        final fieldHeight = (textScaler.scale(14) * 1.4 + 28).clamp(52.0, 80.0);
        final presenceHeight = isMultiLinePresence
            ? (textScaler.scale(13) * 1.4 + 14) +
                  4 +
                  (textScaler.scale(13) * 1.4 + 28)
            : (textScaler.scale(13) * 1.4 + 28).clamp(44.0, 64.0);
        final headerHeight =
            8 + labelHeight + fieldHeight + 10 + presenceHeight + 14;

        return CustomScrollView(
          key: const ValueKey('session-step-2'),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _buildStep2TopSection(
                  minPlayers,
                  activeDraft,
                  activePlayers,
                ),
              ),
            ),
            SliverPersistentHeader(
              pinned: true,
              delegate: _StickySearchHeaderDelegate(
                height: headerHeight,
                child: Container(
                  color: context.colors.background950,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _buildSearchAndPresenceSection(
                    activePlayers,
                    filteredPlayers,
                    isSearching,
                  ),
                ),
              ),
            ),
            if (filteredPlayers.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _buildEmptySearchIndicator(),
                ),
              )
            else
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      for (final player in filteredPlayers)
                        _buildPlayerItem(
                          context,
                          player,
                          _selectedPlayerIds.contains(player.id),
                          _playerTeamAssignments[player.id],
                        ),
                    ],
                  ),
                ),
              ),
            if (_playerTeamAssignments.isNotEmpty &&
                _playerTeamAssignments.length == _selectedPlayerIds.length)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  child: TeamAppearanceEditor(
                    editableNames: false,
                    type: _sessionType,
                    names: _teamNames,
                    colors: _teamColors,
                    onNameChanged: (team, name) =>
                        setState(() => _teamNames[teamKey(team)] = name),
                    onColorChanged: (team, color) =>
                        setState(() => _teamColors[teamKey(team)] = color),
                    onReset: (team) => setState(() {
                      _teamColors.remove(teamKey(team));
                    }),
                  ),
                ),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 16)),
          ],
        );
      },
    );
  }

  Widget _buildPlayerItem(
    BuildContext context,
    Player player,
    bool isSelected,
    String? team,
  ) {
    Color avatarBg;
    Color avatarFg;
    if (team == 'A') {
      avatarBg = context.colors.accent500.withValues(alpha: 0.2);
      avatarFg = context.colors.accent400;
    } else if (team == 'B') {
      avatarBg = context.colors.secondary500.withValues(alpha: 0.2);
      avatarFg = context.colors.secondary400;
    } else if (team == 'C') {
      avatarBg = context.colors.primary500.withValues(alpha: 0.2);
      avatarFg = context.colors.primary400;
    } else if (isSelected) {
      avatarBg = context.colors.warning.withValues(alpha: 0.2);
      avatarFg = context.colors.warning;
    } else {
      avatarBg = context.colors.primary500.withValues(alpha: 0.15);
      avatarFg = context.colors.primary400;
    }

    final controls = !isSelected
        ? TextButton.icon(
            icon: const Icon(Remix.add_line, size: 16),
            label: Text(
              'Présent',
              semanticsLabel: 'Marquer ${player.name} présent',
            ),
            style: TextButton.styleFrom(
              foregroundColor: context.colors.primary400,
              backgroundColor: context.colors.primary500.withValues(alpha: 0.1),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () {
              setState(() {
                _selectedPlayerIds.add(player.id);
              });
            },
          )
        : Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            children: [
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'A',
                    label: Text(
                      'A',
                      semanticsLabel: 'Équipe A pour ${player.name}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  ButtonSegment(
                    value: 'B',
                    label: Text(
                      'B',
                      semanticsLabel: 'Équipe B pour ${player.name}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (_sessionType == SessionType.tournament3)
                    ButtonSegment(
                      value: 'C',
                      label: Text(
                        'C',
                        semanticsLabel: 'Équipe C pour ${player.name}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                ],
                selected: team != null ? {team} : <String>{},
                emptySelectionAllowed: true,
                style: SegmentedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  textStyle: Theme.of(context).textTheme.labelLarge
                      ?.copyWith(height: 1.5),
                  backgroundColor: context.colors.background800,
                  selectedBackgroundColor: team == 'A'
                      ? context.colors.accent500.withValues(alpha: 0.3)
                      : team == 'B'
                      ? context.colors.secondary500.withValues(alpha: 0.3)
                      : context.colors.primary500.withValues(alpha: 0.3),
                  selectedForegroundColor: team == 'A'
                      ? context.colors.accent400
                      : team == 'B'
                      ? context.colors.secondary400
                      : context.colors.primary400,
                  visualDensity: VisualDensity.standard,
                ),
                onSelectionChanged: (newSelection) {
                  setState(() {
                    if (newSelection.isEmpty) {
                      _playerTeamAssignments.remove(player.id);
                    } else {
                      _playerTeamAssignments[player.id] = newSelection.first;
                    }
                  });
                },
              ),
              IconButton(
                icon: const Icon(Remix.close_circle_line),
                color: context.colors.foreground500,
                iconSize: 20,
                tooltip: 'Retirer ${player.name} de la séance',
                onPressed: () {
                  setState(() {
                    _selectedPlayerIds.remove(player.id);
                    _playerTeamAssignments.remove(player.id);
                  });
                },
              ),
            ],
          );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: team == 'A'
              ? context.colors.accent500.withValues(alpha: 0.05)
              : team == 'B'
              ? context.colors.secondary500.withValues(alpha: 0.05)
              : team == 'C'
              ? context.colors.primary500.withValues(alpha: 0.05)
              : isSelected
              ? context.colors.warning.withValues(alpha: 0.05)
              : context.colors.background900,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: team == 'A'
                ? context.colors.accent500.withValues(alpha: 0.35)
                : team == 'B'
                ? context.colors.secondary500.withValues(alpha: 0.35)
                : team == 'C'
                ? context.colors.primary500.withValues(alpha: 0.35)
                : isSelected
                ? context.colors.warning.withValues(alpha: 0.35)
                : context.colors.background700,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(14);
            final hasLongName =
                player.name.length > 20 ||
                (player.nickname != null && player.nickname!.length > 20);
            final stacked =
                textScale > 17.5 ||
                constraints.maxWidth < 250 ||
                (isSelected && (constraints.maxWidth < 300 || hasLongName));
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    PlayerAvatar(
                      source: player.avatarUrl,
                      initial: player.name.isEmpty ? '?' : player.name[0],
                      baseColor: avatarFg,
                      backgroundColor: avatarBg,
                      size: 36,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            player.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                          if (player.nickname != null)
                            Text(
                              '« ${player.nickname} »',
                              style: TextStyle(
                                color: context.colors.foreground500,
                                fontSize: 12,
                              ),
                            )
                          else if (isSelected && team == null)
                            Text(
                              _sessionType == SessionType.tournament3
                                  ? 'Choisir A, B ou C'
                                  : 'Choisir A ou B',
                              style: TextStyle(
                                color: context.colors.warning,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (!stacked) controls,
                  ],
                ),
                if (stacked) ...[
                  const SizedBox(height: 8),
                  Align(alignment: Alignment.centerRight, child: controls),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTeamCounterBadge({
    required BuildContext context,
    required String label,
    required Color color,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 4),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 12.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StickySearchHeaderDelegate extends SliverPersistentHeaderDelegate {
  _StickySearchHeaderDelegate({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return SizedBox(height: height, child: child);
  }

  @override
  bool shouldRebuild(covariant _StickySearchHeaderDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}
