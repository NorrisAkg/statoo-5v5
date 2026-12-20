// Material API retained for the pinned Flutter 3.47 SDK.
// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/core/theme/app_colors.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/core/theme/theme_provider.dart';
import 'package:statoo/core/widgets/primary_button.dart';
import 'package:statoo/features/finance/application/finance_providers.dart';
import 'package:statoo/features/finance/domain/financial_defaults.dart';
import 'package:statoo/features/ranking/application/ranking_providers.dart';
import 'package:statoo/features/ranking/domain/mvp_weights.dart';
import 'package:statoo/features/settings/application/home_preferences.dart';
import 'package:statoo/features/settings/application/settings_provider.dart';
import 'package:statoo/features/settings/data/backup_service.dart';
import 'package:statoo/features/settings/domain/backup_payload.dart';
import 'package:statoo/features/settings/presentation/settings_screen.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/shared/data/shared_service.dart';
import 'package:statoo/features/team/application/team_provider.dart';
import 'package:statoo/features/team/domain/team_info.dart';

import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart';

class _FailTheme extends ThemeModeNotifier {
  @override
  ThemeMode build() => ThemeMode.system;
  @override
  Future<void> setThemeMode(ThemeMode mode) async =>
      throw StateError('PRIVATE');
}

class _FailHome extends HomePreferences {
  @override
  Future<bool> build() async => true;
  @override
  Future<void> setVisible(bool value) async => throw StateError('PRIVATE');
}

class _ReloadFailure extends SharedService {
  _ReloadFailure() : super(AppDatabase.instance);
  @override
  Future<void> load() async => throw StateError('PRIVATE');
}

class _Team extends TeamInfoNotifier {
  @override
  Future<TeamInfo?> build() async =>
      const TeamInfo(id: 'qa', name: 'Les amis du quartier — Five du mercredi');
}

class _Weights extends MvpWeightsController {
  @override
  Future<MvpWeights> build() async => MvpWeights.defaults;
}

class _Backup extends BackupService {
  _Backup() : super(AppDatabase.instance);
  int exports = 0;
  int picks = 0;
  int restores = 0;
  Completer<RestoreResult>? restoreGate;
  bool? mergeMode;
  Map<String, String>? confirmedGroups;
  Completer<BackupPayload>? gate;
  bool fail = false;
  BackupPayload? picked;
  @override
  Future<BackupPayload> exportAndShareBackup() async {
    exports++;
    if (fail) throw StateError('PRIVATE');
    return gate != null
        ? await gate!.future
        : BackupPayload(
            version: BackupPayload.currentVersion,
            exportedAt: DateTime(2026, 12, 20),
            team: const {'id': 'qa', 'name': 'QA'},
            players: const [],
            sessions: const [],
            participations: const [],
          );
  }

  @override
  Future<RestoreResult> restoreBackup(
    BackupPayload payload, {
    required bool merge,
    String? targetTeamId,
    Map<String, String>? expectedGroups,
  }) async {
    restores++;
    mergeMode = merge;
    confirmedGroups = expectedGroups;
    return await restoreGate!.future;
  }

  @override
  Future<BackupPayload?> pickBackupFile() async {
    picks++;
    if (fail) throw const FormatException('Fichier invalide.');
    return picked;
  }
}

Future<void> reveal(WidgetTester tester, Finder target) async {
  final scrolling = tester.state<ScrollableState>(find.descendant(
    of: find.byType(ListView).first, matching: find.byType(Scrollable),
  ).first);
  for (var i=0;i<100;i++) {
    if(target.evaluate().isNotEmpty) {
      await Scrollable.ensureVisible(tester.element(target),alignment:0);
      await tester.pumpAndSettle();
      if(target.hitTestable().evaluate().isNotEmpty) return;
    }
    final position=scrolling.position;
    position.jumpTo((position.pixels+120).clamp(position.minScrollExtent,position.maxScrollExtent));
    await tester.pumpAndSettle();
  }
  expect(target.hitTestable(),findsOneWidget);
}

Future<void> _mount(
  WidgetTester t, {
  double width = 393,
  double scale = 1,
  bool dark = false,
  SharedService? shared,
  _Backup? backup,
  bool group = true,
  bool failPrefs = false,
}) async {
  t.view.physicalSize = Size(width, 900);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final service = shared ?? SharedService(AppDatabase.instance);
  addTearDown(service.dispose);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        sharedServiceProvider.overrideWithValue(service),
        if (failPrefs) themeModeProvider.overrideWith(_FailTheme.new),
        if (failPrefs) showPlayerOfMonthProvider.overrideWith(_FailHome.new),
        activeTeamIdProvider.overrideWith(
          () => ActiveTeamIdNotifier(initialValue: group ? 'qa' : null),
        ),
        activeTeamProvider.overrideWith(_Team.new),
        allTeamsProvider.overrideWith(
          (ref) async => [const TeamInfo(id: 'qa', name: 'QA')],
        ),
        teamCountsProvider('qa')
            .overrideWith((ref) async => {'players': 12, 'sessions': 3}),
        minPlayersPerSessionProvider.overrideWith(
          () => MinPlayersNotifier(initialValue: 6),
        ),
        tournamentDrawPointsProvider.overrideWith(
          () => TournamentDrawPointsNotifier(initialValue: 1),
        ),
        mvpWeightsProvider.overrideWith(_Weights.new),
        financialDefaultsProvider.overrideWith(
          (ref) async =>
              const FinancialDefaults(contribution: 750, latePenalty: 250),
        ),
        if (backup != null) backupServiceProvider.overrideWithValue(backup),
      ],
      child: MaterialApp(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: RepaintBoundary(
            key: const ValueKey('sport_capture'),
            child: child,
          ),
        ),
        home: const SettingsScreen(),
      ),
    ),
  );
  await t.pumpAndSettle();
}

void expectWholeWord(WidgetTester tester, Finder target, String word) {
  final paragraph = tester.renderObject<RenderParagraph>(target);
  final text = paragraph.text.toPlainText();
  final start = text.indexOf(word);
  expect(start, greaterThanOrEqualTo(0));
  expect(
    paragraph
        .getBoxesForSelection(
          TextSelection(baseOffset: start, extentOffset: start + word.length),
        )
        .length,
    1,
    reason: 'Mot entier : $word',
  );
}

void main() {
  setUpAll(initializeV2Fonts);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('V2 préférences en tête et thème explicite', (t) async {
    await _mount(t);
    expect(find.text('Apparence & Confort'), findsOneWidget);
    expect(find.text('Clair'), findsOneWidget);
    expect(find.text('Sombre'), findsOneWidget);
    expect(find.text('Système'), findsOneWidget);
    expect(t.getTopLeft(find.text('Apparence & Confort')).dy, lessThan(180));
    await t.tap(find.text('Sombre'));
    await t.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getInt('themeMode'),
      ThemeMode.dark.index,
    );
  });
  testWidgets('V2 palette et hiérarchie des préférences', (t) async {
    await _mount(t);
    final chip = find.byType(ChoiceChip).first;
    expect(
      t.widget<ChoiceChip>(chip).selectedColor,
      t.element(chip).colors.primary500,
    );
    final heading = t.widget<Text>(find.text('Apparence & Confort'));
    expect(heading.style?.fontSize, greaterThanOrEqualTo(18));
    await reveal(t, find.ancestor(of:find.text('1 pt'),matching:find.byType(ChoiceChip)));
    final draw = find.ancestor(
      of: find.text('1 pt'),
      matching: find.byType(ChoiceChip),
    );
    expect(
      t.widget<ChoiceChip>(draw).selectedColor,
      t.element(draw).colors.primary500,
    );
  });
  for (final dark in [false, true]) {
    testWidgets('V2 mots entiers à 320/200 sombre=$dark', (t) async {
      final b = _Backup()
        ..picked = BackupPayload(
          version: BackupPayload.currentVersion,
          exportedAt: DateTime(2026),
          team: const {'id': 'qa', 'name': 'QA'},
          players: const [],
          sessions: const [],
          participations: const [],
        );
      await _mount(t, backup: b, width: 320, scale: 2, dark: dark);
      final description = find.text(
        'Le calcul et les classements restent inchangés.',
      );
      await reveal(t, description);
      expectWholeWord(t, description, 'classements');
      final effects = find.text('Animations et effets de célébration');
      await reveal(t, effects);
      expectWholeWord(t, effects, 'Animations');
      expectWholeWord(t, effects, 'célébration');
      final export = find.text('Exporter la sauvegarde');
      await reveal(t, export);
      expectWholeWord(t, export, 'sauvegarde');
      await reveal(t, find.text('Restaurer un fichier'));
      await t.tap(find.text('Restaurer un fichier'));
      await t.pumpAndSettle();
      expectWholeWord(t, find.text('Restaurer une sauvegarde'), 'sauvegarde');
    });
  }
  testWidgets('V2 effet personnel persistant et sans valeur fictive', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'celebration_effects': false});
    await _mount(t);
    final label = find.text('Animations et effets de célébration');
    await reveal(t, label);
    final tile = find.ancestor(
      of: label,
      matching: find.byType(SwitchListTile),
    );
    expect(t.widget<SwitchListTile>(tile).value, isFalse);
    await t.tap(tile);
    await t.pumpAndSettle();
    expect(
      (await SharedPreferences.getInstance()).getBool('celebration_effects'),
      isTrue,
    );
  });
  testWidgets('V2 erreurs de préférence récupérables sans détails techniques', (
    t,
  ) async {
    await _mount(t, failPrefs: true);
    await t.tap(find.text('Sombre'));
    await t.pumpAndSettle();
    expect(
      find.text('Impossible d’enregistrer la préférence. Réessayez.'),
      findsOneWidget,
    );
    final target = find.text('Afficher le joueur du mois sur l’accueil');
    await reveal(t, target);
    await t.tap(target);
    await t.pumpAndSettle();
    expect(find.textContaining('PRIVATE'), findsNothing);
    expect(t.takeException(), isNull);
  });
  for (final scale in [1.0, 2.0]) {
    testWidgets(
      'V2 aperçu restauration lisible et annulation sans écriture $scale',
      (t) async {
        final b = _Backup()
          ..picked = BackupPayload(
            version: BackupPayload.currentVersion,
            exportedAt: DateTime(2026),
            team: const {
              'id': 'qa',
              'name': 'Les amis du quartier — nom très long',
            },
            players: List.generate(12, (i) => {'id': 'p$i'}),
            sessions: List.generate(24, (i) => {'id': 's$i'}),
            participations: const [],
          );
        await _mount(t, backup: b, width: 320, scale: scale);
        await reveal(t, find.text('Restaurer un fichier'));
        await t.tap(find.text('Restaurer un fichier'));
        await t.pumpAndSettle();
        expect(find.text('Fichier valide détecté'), findsOneWidget);
        expect(t.takeException(), isNull);
        await captureSport(t, 'restauration-320-$scale-clair');
        final cancel = find.text('Annuler');
        await t.ensureVisible(cancel);
        await t.tap(cancel);
        await t.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
      },
    );
  }
  for (final mode in ['success', 'error', 'cancel']) {
    testWidgets('V2 sauvegarde information fidèle $mode', (t) async {
      final b = _Backup()..fail = mode == 'error';
      await _mount(t, backup: b);
      final target = find.text(
        mode == 'cancel' ? 'Restaurer un fichier' : 'Exporter la sauvegarde',
      );
      await reveal(t, target);
      expect(find.text('Dernière sauvegarde : non vérifiée'), findsOneWidget);
      await t.tap(target);
      await t.pumpAndSettle();
      expect(find.textContaining('PRIVATE'), findsNothing);
      if (mode == 'success') {
        expect(b.exports, 1);
        expect(
          find.textContaining('Fichier de sauvegarde préparé'),
          findsOneWidget,
        );
        expect(find.textContaining('Sauvegarde exportée'), findsNothing);
      }
      if (mode == 'error') {
        expect(
          find.text('Impossible de préparer la sauvegarde. Réessayez.'),
          findsOneWidget,
        );
      }
      if (mode == 'cancel') {
        expect(b.picks, 1);
        expect(find.byType(Dialog), findsNothing);
        expect(find.textContaining('réussie'), findsNothing);
      }
    });
  }
  testWidgets('V2 sauvegarde attente protège double clic et sortie', (t) async {
    final b = _Backup()..gate = Completer<BackupPayload>();
    await _mount(t, backup: b);
    final target = find.text('Exporter la sauvegarde');
    await reveal(t, target);
    await t.tap(target);
    await t.pump();
    await t.tap(target);
    await t.pump();
    expect(b.exports, 1);
    expect(find.text('Préparation du fichier…'), findsOneWidget);
    await t.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Autre écran'))),
    );
    b.gate!.complete(
      BackupPayload(
        version: BackupPayload.currentVersion,
        exportedAt: DateTime(2026),
        team: null,
        players: const [],
        sessions: const [],
        participations: const [],
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Autre écran'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'V2 restauration effectuée distingue échec actualisation et échec mutation',
    (t) async {
      final b = _Backup()
        ..restoreGate = Completer<RestoreResult>()
        ..picked = BackupPayload(
          version: BackupPayload.currentVersion,
          exportedAt: DateTime(2026),
          team: const {'id': 'qa', 'name': 'QA'},
          players: const [],
          sessions: const [],
          participations: const [],
        );
      await _mount(t, backup: b, shared: _ReloadFailure());
      await reveal(t, find.text('Restaurer un fichier'));
      await t.tap(find.text('Restaurer un fichier'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Fusionner les données'));
      await t.tap(find.text('Fusionner les données'));
      await t.pump();
      b.restoreGate!.complete(
        const RestoreResult(
          isMerge: true,
          teamName: 'QA',
          importedPlayersCount: 0,
          importedSessionsCount: 0,
          importedParticipationsCount: 0,
        ),
      );
      await t.pumpAndSettle();
      expect(
        find.text(
          'Données restaurées. Actualisation impossible ; fermez puis rouvrez l’application.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('PRIVATE'), findsNothing);
      expect(b.restores, 1);
    },
  );
  for (final merge in [true, false]) {
    testWidgets(
      'V2 restauration attente confirmation et retour protégé merge=$merge',
      (t) async {
        final b = _Backup()
          ..restoreGate = Completer<RestoreResult>()
          ..picked = BackupPayload(
            version: BackupPayload.currentVersion,
            exportedAt: DateTime(2026),
            team: const {'id': 'qa', 'name': 'QA'},
            players: const [],
            sessions: const [],
            participations: const [],
          );
        await _mount(t, backup: b);
        await reveal(t, find.text('Restaurer un fichier'));
        await t.tap(find.text('Restaurer un fichier'));
        await t.pumpAndSettle();
        if (!merge) {
          await t.tap(find.text('Remplacer tout'));
          await t.pumpAndSettle();
        }
        final go = find.text(
          merge ? 'Fusionner les données' : 'Remplacer les données',
        );
        await t.ensureVisible(go);
        await t.tap(go);
        await t.pump();
        await t.pump(const Duration(milliseconds: 500));
        if (!merge) {
          expect(
            find.text('Remplacer tous les groupes locaux ?'),
            findsOneWidget,
          );
          await t.tap(find.text('Remplacer toutes les données'));
          await t.pump();
          await t.pump(const Duration(milliseconds: 500));
        }
        expect(b.restores, 1);
        expect(b.mergeMode, merge);
        if (!merge) expect(b.confirmedGroups, {'qa': 'QA'});
        final export = find.widgetWithText(
          PrimaryButton,
          'Exporter la sauvegarde',
        );
        expect(t.widget<PrimaryButton>(export).onPressed, isNull);
        await t.binding.handlePopRoute();
        await t.pump();
        expect(find.text('Restauration en cours...'), findsOneWidget);
        b.restoreGate!.completeError(StateError('PRIVATE'));
        await t.pumpAndSettle();
        expect(find.text('Réglages'), findsOneWidget);
        expect(find.textContaining('PRIVATE'), findsNothing);
        expect(t.takeException(), isNull);
      },
    );
  }
  for (final scope in ['none', 'local', 'shared', 'protected']) {
    testWidgets('V2 portée des règles $scope', (t) async {
      final s = SharedService(AppDatabase.instance);
      if (scope == 'shared') {
        s.identity = {
          'group_id': 'qa',
          'account': {
            'id': 'me',
            'roles': ['ADMIN'],
          },
        };
      }
      if (scope == 'protected') s.protectedGroups.add('qa');
      await _mount(t, shared: s, group: scope != 'none');
      expect(find.text('Préférences personnelles sur cet appareil'),findsWidgets);
      await reveal(t, find.text('Terrain & Calcul du MVP'));
      expect(find.text('Format par défaut : 5v5'), findsNothing);
      if (scope == 'shared' || scope == 'protected') {
        expect(
          find.text('Règles communes du groupe partagé · Consultation'),
          findsOneWidget,
        );
      }
    });
  }
  for (final width in [320.0, 393.0, 1440.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final dark in [false, true]) {
        testWidgets('V2 réglages cadrés $width $scale $dark', (t) async {
          await _mount(
            t,
            width: width,
            scale: scale,
            dark: dark,
            backup: _Backup(),
          );
          expect(t.takeException(), isNull);
          await captureSport(
            t,
            'preferences-${width.toInt()}-$scale-${dark ? 'sombre' : 'clair'}',
          );
          await reveal(t, find.text('Animations et effets de célébration'));
          await captureSport(
            t,
            'confort-${width.toInt()}-$scale-${dark ? 'sombre' : 'clair'}',
          );
          for (final e in [
            ('Terrain & Calcul du MVP', 'terrain'),
            ('Caisse & Cotisations', 'caisse'),
            ('Sauvegarde locale & Portabilité', 'sauvegarde'),
          ]) {
            await reveal(t, find.text(e.$1));
            await captureSport(
              t,
              '${e.$2}-${width.toInt()}-$scale-${dark ? 'sombre' : 'clair'}',
            );
            expect(t.takeException(), isNull);
          }
          await reveal(t, find.text('Exporter la sauvegarde'));
          await captureSport(
            t,
            'sauvegarde-actions-${width.toInt()}-$scale-${dark ? 'sombre' : 'clair'}',
          );
        });
      }
    }
  }
}
