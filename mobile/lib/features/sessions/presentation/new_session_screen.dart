import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/player_sort.dart';
import '../../../core/widgets/adaptive_row.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_error_state.dart';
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
import '../domain/participation.dart';
import '../domain/session.dart';
import '../domain/session_close_rules.dart';
import '../domain/session_preparation.dart';
import '../domain/session_team_names.dart';
import '../domain/team_appearance.dart';
import 'composition_overview.dart';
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
  String? _submitError;
  final Map<String, String> _teamNames = drawSessionTeamNames(
    SessionType.tournament3,
  );
  final Map<String, int> _teamColors = {};

  bool _rosterDecisionOpen = false;
  bool _compositionDecisionOpen = false;
  bool get _editingLocked =>
      _isSubmitting || _compositionDecisionOpen || _rosterDecisionOpen;
  bool get _canEdit =>
      mounted &&
      !_editingLocked &&
      ref.read(canWriteProvider('sport')) &&
      ModalRoute.of(context)?.isCurrent != false;

  Set<String>? _eligibleIds() {
    final players = ref.read(playersListProvider);
    if (players.isLoading || players.hasError || !players.hasValue) return null;
    final group = ref.read(activeTeamIdProvider);
    return players.requireValue
        .where((p) => p.isActive && p.teamId == group)
        .map((p) => p.id)
        .toSet();
  }

  String? _compositionIssue() {
    final players = ref.read(playersListProvider);
    if (players.hasError) return 'Effectif indisponible. Réessayez.';
    final eligible = _eligibleIds();
    if (eligible == null) return 'Chargement de l’effectif…';
    if (_selectedPlayerIds.difference(eligible).isNotEmpty) {
      return 'Des joueurs sont devenus indisponibles. Vérifiez votre sélection.';
    }
    final appearance = teamAppearanceError(
      _sessionType,
      _teamNames,
      _teamColors,
    );
    if (appearance != null) return appearance;
    final minimum = ref.read(minPlayersPerSessionProvider);
    if (_selectedPlayerIds.length < minimum) {
      return 'Sélectionnez au moins $minimum joueurs pour débuter la séance (défini dans les réglages).';
    }
    final teams = ['A', 'B', if (_sessionType == SessionType.tournament3) 'C'];
    if (_playerTeamAssignments.length != _selectedPlayerIds.length ||
        _playerTeamAssignments.entries.any(
          (e) =>
              !_selectedPlayerIds.contains(e.key) || !teams.contains(e.value),
        )) {
      return _sessionType == SessionType.tournament3
          ? "Tous les joueurs présents doivent être assignés à l'équipe A, B ou C."
          : "Tous les joueurs présents doivent être assignés à l'équipe A ou B.";
    }
    final blockers = startBlockers(
      session: Session(
        id: 'composition',
        playedAt: _selectedDate,
        sessionType: _sessionType,
        allowUnevenTeams: _allowUnevenTeams,
      ),
      teamACount: _playerTeamAssignments.values.where((v) => v == 'A').length,
      teamBCount: _playerTeamAssignments.values.where((v) => v == 'B').length,
      teamCCount: _sessionType == SessionType.tournament3
          ? _playerTeamAssignments.values.where((v) => v == 'C').length
          : null,
      minimumPlayers: minimum,
    );
    if (blockers.contains(CloseBlocker.unevenTeams)) {
      return _sessionType == SessionType.tournament3
          ? "L'écart d'effectif entre les 3 équipes ne peut dépasser 1 (activez l'option sinon)."
          : "L'écart d'effectif entre les équipes ne peut dépasser 1 (activez l'option sinon).";
    }
    return null;
  }

  Future<bool> _confirmCompositionChange({required bool clear}) async {
    if (!_canEdit) return false;
    final scope = _preparationScope;
    final selected = Set<String>.of(_selectedPlayerIds);
    final assignments = Map<String, String>.of(_playerTeamAssignments);
    final eligible = _eligibleIds();
    var decided = false;
    void decide(BuildContext dialog, bool accept) {
      if (decided || !dialog.mounted) return;
      decided = true;
      Navigator.of(dialog).pop(accept);
    }

    setState(() => _compositionDecisionOpen = true);
    try {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          scrollable: true,
          title: Text(
            clear ? 'Effacer les affectations ?' : 'Relancer le tirage ?',
          ),
          content: Text(
            clear
                ? 'Les équipes seront vidées. Les joueurs restent présents, leurs noms, couleurs et la recherche sont conservés.'
                : 'Les affectations actuelles seront remplacées. Les présents, noms, couleurs et la recherche sont conservés.',
          ),
          actions: [
            TextButton(
              onPressed: () => decide(dialog, false),
              child: const Text('Conserver les équipes'),
            ),
            FilledButton(
              onPressed: () => decide(dialog, true),
              child: Text(clear ? 'Effacer les affectations' : 'Relancer'),
            ),
          ],
        ),
      );
      if (!mounted ||
          accepted != true ||
          _preparationScope != scope ||
          !ref.read(canWriteProvider('sport')) ||
          ModalRoute.of(context)?.isCurrent == false) {
        return false;
      }
      if (!setEquals(eligible, _eligibleIds()) ||
          !setEquals(selected, _selectedPlayerIds) ||
          !mapEquals(assignments, _playerTeamAssignments)) {
        _rosterNotice('Effectif modifié. Vérifiez votre sélection.');
        return false;
      }
      return true;
    } finally {
      if (mounted) setState(() => _compositionDecisionOpen = false);
    }
  }

  Future<void> _drawTeams() async {
    if (!_canEdit || _selectedPlayerIds.isEmpty) return;
    if (_playerTeamAssignments.isNotEmpty &&
        !await _confirmCompositionChange(clear: false)) {
      return;
    }
    if (!_canEdit) return;
    setState(() {
      final selected = _selectedPlayerIds.toList()..shuffle();
      final teams = [
        'A',
        'B',
        if (_sessionType == SessionType.tournament3) 'C',
      ];
      _playerTeamAssignments.clear();
      for (var i = 0; i < selected.length; i++) {
        _playerTeamAssignments[selected[i]] = teams[i % teams.length];
      }
    });
  }

  Future<void> _clearAssignments() async {
    if (!_canEdit || _playerTeamAssignments.isEmpty) return;
    if (!await _confirmCompositionChange(clear: true) || !_canEdit) return;
    setState(_playerTeamAssignments.clear);
  }

  void _clearUnavailablePlayers() {
    if (!_canEdit) return;
    final eligible = _eligibleIds();
    if (eligible == null) return;
    setState(() {
      _selectedPlayerIds.removeWhere((id) => !eligible.contains(id));
      _playerTeamAssignments.removeWhere((id, _) => !eligible.contains(id));
    });
  }

  void _changeColor(Team team, int? color) {
    if (!_canEdit) return;
    setState(() {
      if (color == null) {
        _teamColors.remove(teamKey(team));
      } else {
        _teamColors[teamKey(team)] = color;
      }
    });
  }

  Widget _buildCompositionColors() => ExpansionTile(
    title: const Text('Couleurs des équipes'),
    children: [
      TeamAppearanceEditor(
        editableNames: false,
        type: _sessionType,
        names: _teamNames,
        colors: _teamColors,
        onNameChanged: (_, _) {},
        onColorChanged: _changeColor,
        onReset: (team) => _changeColor(team, null),
      ),
    ],
  );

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
    if (!_canEdit) return;
    if (_currentStep == 1) {
      setState(() => _currentStep = 2);
    } else {
      unawaited(_startSession());
    }
  }

  Future<bool> _onWillPop() async {
    if (_editingLocked) return false;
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
    if (!_canEdit) return;
    final issue = _compositionIssue();
    if (issue != null) {
      _rosterNotice(issue);
      return;
    }
    final initialActive = ref.read(activeDraftSessionProvider);
    if (initialActive.isLoading ||
        initialActive.hasError ||
        !initialActive.hasValue) {
      return;
    }
    final requestedDraft = initialActive.value != null;
    final scope = _preparationScope;
    final controller = ref.read(sessionsControllerProvider);
    final assignments = Map<String, String>.of(_playerTeamAssignments);
    final names = Map<String, String>.of(_teamNames);
    final colors = Map<String, int>.of(_teamColors);
    final playedAt = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );
    bool current() =>
        mounted &&
        _preparationScope == scope &&
        ModalRoute.of(context)?.isCurrent != false;
    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });
    try {
      final referenceProvider = nextSessionReferenceProvider(_selectedDate);
      final autoRef = ref.read(referenceProvider).hasError
          ? await ref.refresh(referenceProvider.future)
          : await ref.read(referenceProvider.future);
      if (!current() || !ref.read(canWriteProvider('sport'))) return;
      final freshIssue = _compositionIssue();
      if (freshIssue != null) {
        _rosterNotice(freshIssue);
        return;
      }
      if (!mapEquals(assignments, _playerTeamAssignments)) return;
      final active = ref.read(activeDraftSessionProvider);
      if (active.isLoading || active.hasError || !active.hasValue) return;
      final startImmediately = !requestedDraft && active.value == null;
      final reference = autoRef.trim();
      final sessionId = await controller.createDraftSession(
        playedAt: playedAt,
        isRanked: _isRanked,
        sessionType: _sessionType,
        drawPoints: ref.read(tournamentDrawPointsProvider),
        allowUnevenTeams: _allowUnevenTeams,
        playerTeamAssignments: assignments,
        teamNames: {
          for (final key in [
            'A',
            'B',
            if (_sessionType == SessionType.tournament3) 'C',
          ])
            key: names[key]!,
        },
        teamColors: colors,
        occurrenceId: reference.isEmpty ? null : reference,
        startImmediately: startImmediately,
      );
      if (!mounted || !current()) return;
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
    } on Object {
      if (current()) {
        setState(
          () => _submitError = 'Création impossible. Réessayez ; votre composition est conservée.',
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _pickDate() async {
    if (!_canEdit) return;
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
    if (!_canEdit) return;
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
    if (!_canEdit) return;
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
          title: Text(_currentStep == 2 ? 'Composition' : 'Nouvelle séance'),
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
                : AbsorbPointer(
                    absorbing: _editingLocked,
                    child: Column(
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
    ref
      ..watch(playersListProvider)
      ..watch(minPlayersPerSessionProvider);
    final active = ref.watch(activeDraftSessionProvider);
    final unknownActive =
        active.isLoading || active.hasError || !active.hasValue;
    final issue = _currentStep == 2 ? _compositionIssue() : null;
    final eligible = _eligibleIds();
    final unavailable =
        eligible != null && _selectedPlayerIds.difference(eligible).isNotEmpty;
    final previous = OutlinedButton.icon(
      icon: const Icon(Remix.arrow_left_line, size: 18),
      label: const Text('Précédent'),
      onPressed: _editingLocked ? null : _prevStep,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(vertical: 16),
      ),
    );
    final String label;
    if (_currentStep == 1) {
      label = 'Continuer';
    } else if (unknownActive) {
      label = 'Vérifier la séance en cours';
    } else {
      label = active.value != null
          ? 'Enregistrer en brouillon'
          : 'Débuter la séance';
    }
    final primary = PrimaryButton(
      key: _currentStep == 2 ? const ValueKey('composition-submit') : null,
      label: label,
      icon: _currentStep == 1
          ? Remix.arrow_right_line
          : active.value != null
          ? Remix.file_list_line
          : Remix.play_fill,
      isLoading: _isSubmitting,
      onPressed:
          _editingLocked ||
              (_currentStep == 2 && (issue != null || unknownActive))
          ? null
          : _nextStep,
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
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_currentStep == 2) ...[
              Semantics(
                liveRegion: true,
                child: Text(
                  _isSubmitting
                      ? 'Enregistrement de la séance…'
                      : issue ??
                            _submitError ??
                            (unknownActive
                                ? (active.hasError
                                      ? 'Impossible de vérifier la séance en cours.'
                                      : 'Vérification de la séance en cours…')
                                : active.value != null
                                ? 'Composition prête · la séance sera enregistrée en brouillon.'
                                : 'Composition prête · la séance démarrera immédiatement.'),
                  key: const ValueKey('composition-readiness'),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              if (active.hasError)
                TextButton(
                  onPressed: _editingLocked
                      ? null
                      : () => ref.invalidate(activeDraftSessionProvider),
                  child: const Text('Réessayer la séance en cours'),
                ),
              if (unavailable)
                TextButton(
                  onPressed: _editingLocked ? null : _clearUnavailablePlayers,
                  child: const Text('Retirer les joueurs indisponibles'),
                ),
              const SizedBox(height: 12),
            ],
            if (stackActions)
              Column(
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
            else
              Row(
                children: [
                  if (_currentStep > 1) ...[
                    Expanded(child: previous),
                    const SizedBox(width: 12),
                  ],
                  Expanded(flex: 2, child: primary),
                ],
              ),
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
                  if (!_canEdit) return;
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
                onChanged: (val) {
                  if (_canEdit) setState(() => _isRanked = val);
                },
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
                onChanged: (val) {
                  if (_canEdit) setState(() => _allowUnevenTeams = val);
                },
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
    if (!_canEdit) {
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
            child: AdaptiveRow(
              minimumRowWidth: 600,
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
                    if (!_canEdit) return;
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
      ],
    );
  }

  Widget _buildCompositionControls() {
    final isTournament = _sessionType == SessionType.tournament3;
    final countA = _playerTeamAssignments.values.where((v) => v == 'A').length;
    final countB = _playerTeamAssignments.values.where((v) => v == 'B').length;
    final countC = _playerTeamAssignments.values.where((v) => v == 'C').length;
    final unassignedCount =
        _selectedPlayerIds.length -
        countA -
        countB -
        (isTournament ? countC : 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CompositionOverview(
          type: _sessionType,
          names: _teamNames,
          colors: _teamColors,
          counts: {'A': countA, 'B': countB, if (isTournament) 'C': countC},
          unassigned: unassignedCount,
          hasAssignments: _playerTeamAssignments.isNotEmpty,
          onDraw: _canEdit && _selectedPlayerIds.isNotEmpty
              ? () => unawaited(_drawTeams())
              : null,
          onClear: _canEdit && _playerTeamAssignments.isNotEmpty
              ? () => unawaited(_clearAssignments())
              : null,
        ),
        const SizedBox(height: 12),
        _buildCompositionColors(),
        if (ref.watch(canWriteProvider('members'))) ...[
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: const Icon(Remix.user_add_line, size: 18),
              label: const Text('Nouveau joueur'),
              onPressed: !_canEdit
                  ? null
                  : () => unawaited(
                      showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (_) => const NewPlayerBottomSheet(),
                      ),
                    ),
            ),
          ),
        ],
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
            enabled: !_editingLocked,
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
                        if (!_canEdit) return;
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
            onChanged: (val) {
              if (_canEdit) setState(() => _searchQuery = val);
            },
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
                minimumSize: const Size(48, 48),
                visualDensity: VisualDensity.standard,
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
    final activeSnapshot = ref.watch(activeDraftSessionProvider);
    final activeDraft = activeSnapshot.isLoading || activeSnapshot.hasError
        ? null
        : activeSnapshot.value;

    return playersAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => SingleChildScrollView(
        child: AppErrorState(
          message: 'Impossible de charger l’effectif.',
          retryLabel: 'Réessayer l’effectif',
          onRetry: () => ref.invalidate(playersListProvider),
        ),
      ),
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
            _buildCompositionControls(),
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
          ],
        );
      },
    );
  }

  Widget _buildStep2Sticky() {
    final playersAsync = ref.watch(playersListProvider);
    final minPlayers = ref.watch(minPlayersPerSessionProvider);
    final activeSnapshot = ref.watch(activeDraftSessionProvider);
    final activeDraft = activeSnapshot.isLoading || activeSnapshot.hasError
        ? null
        : activeSnapshot.value;

    return playersAsync.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (err, _) => SingleChildScrollView(
        child: AppErrorState(
          message: 'Impossible de charger l’effectif.',
          retryLabel: 'Réessayer l’effectif',
          onRetry: () => ref.invalidate(playersListProvider),
        ),
      ),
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
            : (textScaler.scale(13) * 1.4 + 28).clamp(48.0, 72.0);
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
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _buildCompositionControls(),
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
              minimumSize: const Size(48, 48),
              foregroundColor: context.colors.primary400,
              backgroundColor: context.colors.primary500.withValues(alpha: 0.1),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () {
              if (!_canEdit) return;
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
                  if (!_canEdit) return;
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
                  if (!_canEdit) return;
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
        padding: EdgeInsets.symmetric(
          horizontal:
              MediaQuery.sizeOf(context).width < 360 &&
                  MediaQuery.textScalerOf(context).scale(15) > 22
              ? 12
              : 14,
          vertical: 10,
        ),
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
                if (textScale > 22 && constraints.maxWidth < 340)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PlayerAvatar(
                        source: player.avatarUrl,
                        initial: player.name.isEmpty ? '?' : player.name[0],
                        baseColor: avatarFg,
                        backgroundColor: avatarBg,
                        size: 36,
                      ),
                      const SizedBox(height: 8),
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
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (isSelected && team == null)
                        Text(
                          _sessionType == SessionType.tournament3
                              ? 'Choisir A, B ou C'
                              : 'Choisir A ou B',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: context.colors.warning),
                        ),
                    ],
                  )
                else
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
                              ),
                            if (isSelected && team == null)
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
