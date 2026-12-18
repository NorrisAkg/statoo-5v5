import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/finance/application/finance_providers.dart';
import 'package:statoo/features/finance/data/finance_repository.dart';
import 'package:statoo/features/finance/domain/financial_defaults.dart';
import 'package:statoo/features/finance/domain/financial_point.dart';
import 'package:statoo/features/finance/presentation/financial_point_screen.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/players/domain/player.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/shared/data/shared_service.dart';
import 'package:statoo/features/team/application/team_provider.dart';

import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart';

final date = DateTime(2026, 12, 18);

class Members extends PlayersNotifier {
  Members(this.longName);
  final bool longName;
  @override
  Future<List<Player>> build() async => [
    for (final id in ['a', 'b', 'c', 'foreign'])
      Player(
        id: id,
        teamId: id == 'foreign' ? 'other' : 'g',
        name: id == 'a'
            ? (longName
                  ? 'Alice au nom de famille particulièrement long'
                  : 'Alice')
            : id == 'b'
            ? 'Boris'
            : id == 'c'
            ? 'Claire'
            : 'Foreign',
        createdAt: date,
        updatedAt: date,
      ),
  ];
}

class Ledger extends FinanceRepository {
  Ledger() : super(AppDatabase.instance, SharedService(AppDatabase.instance));
  int saves = 0;
  bool fail = false;
  bool loadError = false;
  Completer<void>? gate;
  Completer<void>? loadGate;
  String? savedGroup;
  String? savedSession;
  int pointReads = 0;
  FinancialPoint secondary = FinancialPoint(
    playedAt: date,
    rate: 200,
    lines: const [
      FinancialLine(memberId: 'a', contribution: 77, penaltyPaid: 19),
    ],
  );
  FinancialPoint point = FinancialPoint(
    playedAt: date,
    rate: 100,
    lines: const [
      FinancialLine(
        memberId: 'a',
        contribution: 35,
        penaltyPaid: 7,
        penaltyDue: 10,
        reason: 'retard',
      ),
      FinancialLine(memberId: 'b'),
      FinancialLine(memberId: 'c', contribution: 150),
    ],
  );
  @override
  Future<FinancialPoint?> getPoint(String group, String session) async {
    if (session == 's') await loadGate?.future;
    if (loadError) throw StateError('Lecture refusée');
    return session == 'b' ? secondary : point;
  }

  @override
  Future<bool> isValidated(String group, String session) async => true;
  @override
  Future<List<FinancialPoint>> allPoints(String group) async {
    pointReads++;
    return [point, secondary];
  }

  @override
  Future<FinancialPoint> prepare(
    String group,
    String session,
    DateTime date,
  ) async => session == 'b' ? secondary : point;
  @override
  Future<void> savePoint(
    String group,
    String session,
    FinancialPoint value, {
    String reason = '',
  }) async {
    await gate?.future;
    if (fail) throw StateError('Sauvegarde refusée');
    saves++;
    savedGroup = group;
    savedSession = session;
    if (session == 'b') {
      secondary = value;
    } else {
      point = value;
    }
  }
}

void main() {
  setUpAll(initializeV2Fonts);
  late Ledger repo;
  late ProviderContainer scope;
  setUp(() => repo = Ledger());
  Future<void> mount(
    WidgetTester tester, {
    double width = 393,
    double scale = 1,
    bool dark = false,
    bool longName = false,
    bool settle = true,
    ValueNotifier<String>? sessionIds,
  }) async {
    tester.view.physicalSize = Size(width, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    scope = ProviderContainer(
      overrides: [
        activeTeamIdProvider.overrideWith(
          () => ActiveTeamIdNotifier(initialValue: 'g'),
        ),
        sharedServiceProvider.overrideWithValue(repo.shared),
        financeRepositoryProvider.overrideWithValue(repo),
        playersListProvider.overrideWith(() => Members(longName)),
        sessionDetailProvider('s')
            .overrideWith((ref) async => Session(id: 's', playedAt: date)),
        sessionParticipantsProvider('s').overrideWith((ref) async => []),
        sessionDetailProvider('b')
            .overrideWith((ref) async => Session(id: 'b', playedAt: date)),
        sessionParticipantsProvider('b').overrideWith((ref) async => []),
        financialDefaultsProvider.overrideWith(
          (ref) async => const FinancialDefaults(),
        ),
      ],
    );
    addTearDown(scope.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('sport_capture'),
        child: UncontrolledProviderScope(
          container: scope,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => sessionIds == null
                          ? const FinancialPointScreen(sessionId: 's')
                          : ValueListenableBuilder<String>(
                              valueListenable: sessionIds,
                              builder: (_, id, _) =>
                                  FinancialPointScreen(sessionId: id),
                            ),
                    ),
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  Future<void> tap(
    WidgetTester tester,
    Finder target, {
    bool activate = true,
  }) async {
    if (target.evaluate().isNotEmpty) {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
    }
    if (target.hitTestable().evaluate().isEmpty &&
        find.byType(ListView).evaluate().isNotEmpty) {
      await tester.scrollUntilVisible(
        target.hitTestable(),
        150,
        scrollable: find
            .descendant(
              of: find.byType(ListView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
    }
    if (activate) {
      await tester.tap(target);
      await tester.pumpAndSettle();
    }
  }

  Future<void> search(WidgetTester tester, String query) async {
    final scroll = find
        .descendant(
          of: find.byType(ListView).first,
          matching: find.byType(Scrollable),
        )
        .first;
    tester.state<ScrollableState>(scroll).position.jumpTo(0);
    await tester.pumpAndSettle();
    final input = find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == 'Nom ou surnom',
    );
    await tester.scrollUntilVisible(input, 150, scrollable: scroll);
    await tester.ensureVisible(input);
    await tester.pumpAndSettle();
    await tester.enterText(input, query);
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.descendant(
    of: find.byWidgetPredicate(
      (w) => w is Semantics && w.properties.label == label,
    ),
    matching: find.byType(TextField),
  );
  Future<void> save(WidgetTester tester) async {
    await tap(tester, find.text('Valider le point'));
    await tester.enterText(find.byType(TextField).last, 'Correction QA');
    await tap(tester, find.text('Confirmer'));
  }

  testWidgets('C01 compact, partial, received penalty and no implicit save', (
    tester,
  ) async {
    await mount(tester);
    expect(find.text('Cotisation reçue'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Pénalité reçue : 7 F'), findsOneWidget);
    expect(find.text('Pénalité due : 10 F'), findsOneWidget);
    await tap(tester, find.byKey(const Key('fp_details_a')), activate: false);
    await captureSport(tester, 'compact-partiel');
    await tap(tester, find.byKey(const Key('fp_details_a')));
    expect(
      tester.widget<TextField>(field('Cotisation de Alice')).controller!.text,
      '35',
    );
    expect(find.text('Partiel · 35 F'), findsOneWidget);
    expect(repo.saves, 0);
  });
  testWidgets('C02 collapse, search and tab preserve exact draft', (
    tester,
  ) async {
    await mount(tester);
    await tap(tester, find.byKey(const Key('fp_details_a')));
    await tester.enterText(field('Cotisation de Alice'), '75');
    await tester.pump();
    await tap(tester, find.byKey(const Key('fp_details_a')));
    await search(tester, 'Boris');
    await search(tester, '');
    await tap(tester, find.text('Dépenses').first);
    await tap(tester, find.text('Encaissements'));
    await tap(tester, find.byKey(const Key('fp_details_a')));
    expect(
      tester.widget<TextField>(field('Cotisation de Alice')).controller!.text,
      '75',
    );
    expect(repo.saves, 0);
  });
  for (final scenario in [
    'all',
    'filter',
    'cancel',
    'back',
    'double',
    'group',
    'rights',
  ]) {
    testWidgets('C04-06 bulk $scenario', (tester) async {
      await mount(tester);
      if (scenario == 'filter') {
        await search(tester, 'Alice');
      }
      await tap(tester, find.text('Tout payé'));
      if (scenario == 'all') {
        await captureSport(tester, 'confirmation-tout-paye');
      }
      expect(
        find.textContaining(
          scenario == 'filter' ? '1 membre affiché' : '2 membres affichés',
        ),
        findsWidgets,
      );
      if (scenario == 'cancel') {
        await tap(tester, find.text('Annuler'));
      } else if (scenario == 'back') {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      } else {
        if (scenario == 'group') {
          scope.read(activeTeamIdProvider.notifier).state = 'other';
        }
        if (scenario == 'rights') repo.shared.protectedGroups.add('g');
        final confirm = find.widgetWithText(FilledButton, 'Appliquer');
        if (scenario == 'double') {
          final cb = tester.widget<FilledButton>(confirm).onPressed!;
          cb();
          cb();
          await tester.pumpAndSettle();
        } else {
          await tap(tester, confirm);
        }
      }
      expect(repo.saves, 0);
      if (scenario == 'group' || scenario == 'rights') {
        expect(find.byType(FinancialPointScreen), findsOneWidget);
        return;
      }
      await search(tester, '');
      await save(tester);
      final amounts = {
        for (final l in repo.point.lines) l.memberId: l.contribution,
      };
      final applied = ['all', 'double', 'filter'].contains(scenario);
      expect(amounts, {
        'a': applied ? 100 : 35,
        'b': applied && scenario != 'filter' ? 100 : 0,
        'c': 150,
      });
      expect(repo.point.lines.first.penaltyPaid, 7);
      expect(repo.point.lines.first.penaltyDue, 10);
      expect(repo.savedGroup, 'g');
    });
  }
  for (final state in [
    'readonly',
    'cancelled',
    'zero',
    'empty',
    'error',
    'foreign',
    'none',
  ]) {
    testWidgets('C07-10 safe state $state', (tester) async {
      if (state == 'readonly') repo.shared.protectedGroups.add('g');
      if (state == 'error') repo.loadError = true;
      if (state == 'empty') {
        repo.point = FinancialPoint(playedAt: date, rate: 100, lines: const []);
      }
      if (state == 'zero') {
        repo.point = FinancialPoint(
          playedAt: date,
          rate: 0,
          lines: repo.point.lines,
        );
      }
      if (state == 'cancelled') {
        repo.point = FinancialPoint(
          playedAt: date,
          rate: 100,
          cancelled: true,
          lines: const [FinancialLine(memberId: 'a')],
        );
      }
      if (state == 'foreign') {
        repo.point = FinancialPoint(
          playedAt: date,
          rate: 100,
          lines: const [FinancialLine(memberId: 'foreign')],
        );
      }
      await mount(tester);
      if (state == 'none') {
        await search(tester, 'Unknown');
      }
      expect(find.text('Tout payé'), findsNothing);
      if (state == 'foreign') expect(find.text('Foreign'), findsNothing);
      if (['readonly', 'cancelled'].contains(state)) {
        await tap(tester, find.byKey(const Key('fp_details_a')));
        expect(
          tester.widget<TextField>(field('Cotisation de Alice')).enabled,
          false,
        );
        expect(find.byKey(const Key('fp_toggle_a')), findsNothing);
      }
      expect(repo.saves, 0);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('C09 failed save retains bulk draft and retries', (tester) async {
    await mount(tester);
    await tap(tester, find.text('Tout payé'));
    await tap(tester, find.text('Appliquer'));
    repo.fail = true;
    await save(tester);
    expect(repo.saves, 0);
    expect(find.textContaining('Sauvegarde refusée'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    repo.fail = false;
    await save(tester);
    expect(repo.saves, 1);
    expect(repo.point.lines[1].contribution, 100);
  });
  testWidgets('C09 save confirmation cannot write after group switch', (
    tester,
  ) async {
    await mount(tester);
    await tap(tester, find.text('Valider le point'));
    await tester.enterText(find.byType(TextField).last, 'Correction QA');
    scope.read(activeTeamIdProvider.notifier).state = 'other';
    await tap(tester, find.text('Confirmer'));
    expect(repo.saves, 0);
  });
  testWidgets('C07 loading has no bulk or fake zero', (tester) async {
    repo.loadGate = Completer<void>();
    await mount(tester, settle: false);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Tout payé'), findsNothing);
    expect(find.byType(TextField), findsNothing);
    repo.loadGate!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
  });
  for (final action in ['rate', 'sanction', 'donation']) {
    testWidgets('C06 revoke rights during $action detail', (tester) async {
      await mount(tester);
      if (action == 'sanction') {
        await tap(tester, find.byKey(const Key('fp_details_a')));
        await tap(tester, find.text('Retard / sanction').first);
        await tester.enterText(
          find
              .byType(TextField)
              .at(find.byType(TextField).evaluate().length - 2),
          '200',
        );
      } else if (action == 'rate') {
        await tap(tester, find.text('Modifier'));
        await tester.enterText(find.byType(TextField).last, '200');
      } else {
        await tap(tester, find.text('Autre encaissement / don'));
        final fields = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        );
        await tester.enterText(fields.first, 'Donation QA');
        await tester.enterText(fields.last, '200');
      }
      repo.shared.protectedGroups.add('g');
      await tap(
        tester,
        find.text(
          action == 'rate'
              ? 'Confirmer'
              : action == 'sanction'
              ? 'Enregistrer'
              : 'Ajouter',
        ),
      );
      if (action == 'rate') {
        expect(find.text('Cotisation : 100 F'), findsOneWidget);
      } else if (action == 'sanction') {
        expect(find.text('Pénalité due : 10 F'), findsOneWidget);
        expect(find.text('Pénalité due : 200 F'), findsNothing);
      } else {
        expect(find.text('Donation QA'), findsNothing);
      }
      expect(repo.saves, 0);
    });
  }
  testWidgets('C08 saved callback cannot mutate during validation', (
    tester,
  ) async {
    await mount(tester);
    await tap(tester, find.byKey(const Key('fp_details_a')));
    final cb = tester
        .widget<InkWell>(
          find.descendant(
            of: find.byKey(const Key('fp_toggle_a')),
            matching: find.byType(InkWell),
          ),
        )
        .onTap!;
    await tap(tester, find.text('Valider le point'));
    cb();
    await tester.pumpAndSettle();
    await tap(tester, find.text('Revenir'));
    expect(
      tester.widget<TextField>(field('Cotisation de Alice')).controller!.text,
      '35',
    );
  });
  testWidgets('C04 already paid exposes disabled bulk', (tester) async {
    repo.point = FinancialPoint(
      playedAt: date,
      rate: 100,
      lines: const [FinancialLine(memberId: 'a', contribution: 150)],
    );
    await mount(tester);
    final bulk = find.widgetWithText(TextButton, 'Tout payé');
    expect(bulk, findsOneWidget);
    expect(tester.widget<TextButton>(bulk).onPressed, isNull);
  });
  for (final fail in [false, true]) {
    testWidgets('C10 pending save outlives source form fail=$fail', (
      tester,
    ) async {
      final ids = ValueNotifier('s');
      addTearDown(ids.dispose);
      await mount(tester, sessionIds: ids);
      expect((await scope.read(financialTotalsProvider.future)).cash, 288);
      expect(repo.pointReads, 1);
      await tap(tester, find.byKey(const Key('fp_details_a')));
      await tester.enterText(field('Cotisation de Alice'), '50');
      await tester.pump();
      repo
        ..gate = Completer<void>()
        ..fail = fail;
      await save(tester);
      ids.value = 'b';
      await tester.pumpAndSettle();
      repo.gate!.complete();
      await tester.pumpAndSettle();
      expect(repo.saves, fail ? 0 : 1);
      expect(repo.savedSession, fail ? null : 's');
      expect(repo.secondary.lines.single.contribution, 77);
      expect(
        (await scope.read(financialTotalsProvider.future)).cash,
        fail ? 288 : 303,
      );
      expect(repo.pointReads, fail ? 1 : 2);
      expect(find.textContaining('Point enregistré'), findsNothing);
      expect(find.text('Cotisation : 200 F'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  for (final stage in ['normal', 'bulk', 'save', 'load']) {
    testWidgets('C10 session identity changes during $stage', (tester) async {
      final ids = ValueNotifier('s');
      addTearDown(ids.dispose);
      if (stage == 'load') repo.loadGate = Completer<void>();
      await mount(tester, sessionIds: ids, settle: stage != 'load');
      if (stage == 'bulk') await tap(tester, find.text('Tout payé'));
      if (stage == 'save') {
        await tap(tester, find.text('Valider le point'));
        await tester.enterText(
          find.byType(TextField).last,
          'Correction ancienne séance',
        );
      }
      ids.value = 'b';
      await tester.pumpAndSettle();
      if (stage == 'bulk') await tap(tester, find.text('Appliquer'));
      if (stage == 'save') await tap(tester, find.text('Confirmer'));
      if (stage == 'load') {
        repo.loadGate!.complete();
        await tester.pumpAndSettle();
      }
      expect(repo.saves, 0);
      expect(find.text('Cotisation : 200 F'), findsOneWidget);
      await tap(tester, find.byKey(const Key('fp_details_a')));
      expect(
        tester.widget<TextField>(field('Cotisation de Alice')).controller!.text,
        '77',
      );
      await save(tester);
      expect(repo.savedSession, 'b');
      expect(repo.secondary.lines.single.contribution, 77);
      expect(repo.secondary.lines.single.penaltyPaid, 19);
      expect(repo.point.lines.first.contribution, 35);
      expect(tester.takeException(), isNull);
    });
  }
  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final dark in [false, true]) {
        testWidgets('C11 bulk dialog $width/$scale/$dark', (tester) async {
          await mount(tester, width: width, scale: scale, dark: dark);
          await tap(tester, find.text('Tout payé'));
          final title = find.text('Marquer les cotisations payées ?');
          final paragraph = tester.renderObject<RenderParagraph>(title);
          const text = 'Marquer les cotisations payées ?';
          final start = text.indexOf('cotisations');
          expect(
            paragraph.getBoxesForSelection(
              TextSelection(
                baseOffset: start,
                extentOffset: start + 'cotisations'.length,
              ),
            ),
            hasLength(1),
          );
          expect(find.text('Annuler').hitTestable(), findsOneWidget);
          expect(find.text('Appliquer').hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
          await captureSport(tester, 'confirmation-$width-$scale-$dark');
          await tap(tester, find.text('Annuler'));
          expect(repo.saves, 0);
        });
        testWidgets('C11 compact and detail $width/$scale/$dark', (
          tester,
        ) async {
          repo.point = FinancialPoint(
            playedAt: date,
            rate: 100,
            lines: const [
              FinancialLine(memberId: 'a', contribution: 999999999999),
            ],
          );
          await mount(
            tester,
            width: width,
            scale: scale,
            dark: dark,
            longName: true,
          );
          final details = find.byKey(const Key('fp_details_a'));
          await tester.scrollUntilVisible(
            details,
            200,
            scrollable: find
                .descendant(
                  of: find.byType(ListView).first,
                  matching: find.byType(Scrollable),
                )
                .first,
          );
          expect(find.text('Cotisation reçue'), findsNothing);
          expect(tester.getSize(details).height, greaterThanOrEqualTo(48));
          expect(tester.takeException(), isNull);
          await tap(tester, details, activate: false);
          await captureSport(tester, 'compact-$width-$scale-$dark');
          await tap(tester, details);
          final f = field(
            'Cotisation de Alice au nom de famille particulièrement long',
          );
          await tester.ensureVisible(f);
          await tester.enterText(f, '999999999999');
          await tester.pump();
          tester.view.viewInsets = const FakeViewPadding(bottom: 280);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          tester.view.resetViewInsets();
          await tester.pumpAndSettle();
          final p = tester.renderObject<RenderParagraph>(
            find.text('Alice au nom de famille particulièrement long'),
          );
          const name = 'Alice au nom de famille particulièrement long';
          final offset = name.indexOf('particulièrement');
          expect(
            p.getBoxesForSelection(
              TextSelection(
                baseOffset: offset,
                extentOffset: offset + 'particulièrement'.length,
              ),
            ),
            hasLength(1),
          );
          expect(tester.takeException(), isNull);
          await captureSport(tester, 'detail-$width-$scale-$dark');
        });
      }
    }
  }
}
