import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/core/widgets/app_card.dart';
import 'package:statoo/core/widgets/primary_button.dart';
import 'package:statoo/features/finance/application/finance_providers.dart';
import 'package:statoo/features/finance/data/finance_repository.dart';
import 'package:statoo/features/finance/domain/financial_point.dart';
import 'package:statoo/features/finance/domain/financial_report.dart';
import 'package:statoo/features/finance/presentation/finances_screen.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/players/domain/player.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/shared/data/shared_service.dart';
import 'package:statoo/features/team/application/team_provider.dart';

import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart';

final day = DateTime(2020);
Player member(
  String id, {
  String? name,
  String? nick,
  bool active = true,
  String team = 'g',
}) => Player(
  id: id,
  teamId: team,
  name: name ?? id,
  nickname: nick,
  isActive: active,
  createdAt: day,
  updatedAt: day,
);
FinancialReport sample({bool complete = true, int cash = 18500}) =>
    FinancialReport(
      asOf: day,
      cash: cash,
      openingDate: day,
      members: const {
        'Alice': MemberFinancialPosition(
          contributionsPaid: 100,
          contributionsExpected: 100,
        ),
        'Boris': MemberFinancialPosition(
          contributionsPaid: 50,
          contributionsExpected: 100,
        ),
        'Claire': MemberFinancialPosition(
          contributionsPaid: 200,
          contributionsExpected: 100,
          penaltiesExpected: 20,
        ),
        'Diane': MemberFinancialPosition(
          contributionsPaid: 200,
          contributionsExpected: 100,
        ),
        'Émile': MemberFinancialPosition(
          contributionsPaid: 50,
          contributionsExpected: 100,
          penaltiesPaid: 100,
        ),
        'Hélène': MemberFinancialPosition(penaltiesPaid: 50),
        'Foreign': MemberFinancialPosition(contributionsExpected: 999),
      },
      pendingPeriods: complete
          ? const []
          : [PendingFinancialPeriod(sessionId: 'missing', date: day)],
    );

class GroupShared extends SharedService {
  GroupShared() : super(AppDatabase.instance);
  Completer<void>? gate;
  @override
  Future<void> synchronize() async {
    if (gate != null) await gate!.future;
  }
}

class GroupLedger extends FinanceRepository {
  GroupLedger(super.database, super.shared);
  bool pointsError = false;
  bool pendingError = false;
  bool periodsError = false;
  int reads = 0;
  int writes = 0;
  FinancialPoint point = FinancialPoint(
    playedAt: day,
    rate: 100,
    lines: const [FinancialLine(memberId: 'Alice', contribution: 50)],
  );
  @override
  Future<List<FinancialPoint>> allPoints(String group) async {
    reads++;
    if (pointsError) throw StateError('private ledger failure');
    return [point];
  }

  @override
  Future<List<PendingFinancialPeriod>> pendingPeriods(
    String group, {
    required DateTime asOf,
    DateTime? since,
  }) async {
    if (pendingError) throw StateError('private pending failure');
    return [];
  }

  @override
  Future<Map<String, FinancialPoint>> periods(String group) async {
    if (periodsError) throw StateError('private periods failure');
    return {'period-$group': point};
  }

  @override
  Future<void> savePoint(
    String group,
    String id,
    FinancialPoint p, {
    String reason = '',
  }) async {
    writes++;
    point = p;
  }
}

class GroupPlayers extends PlayersNotifier {
  GroupPlayers(this.f);
  final FinanceFixture f;
  @override
  Future<List<Player>> build() async {
    final id = ref.watch(activeTeamIdProvider);
    f.playerReads++;
    if (f.playerGates[id] != null) return await f.playerGates[id]!.future;
    if (f.playerError) throw StateError('private roster failure');
    return f.members[id] ?? [];
  }
}

class FinanceFixture {
  final service = GroupShared();
  late final ledger = GroupLedger(AppDatabase.instance, service);
  final members = <String, List<Player>>{
    'g': [
      member('Alice'),
      member('Boris', active: false),
      member('Claire', nick: 'Reine des passes'),
      member('Diane'),
      member('Émile'),
      member('Fanny'),
      member('Hélène'),
      member('Foreign', team: 'h'),
    ],
    'h': [member('Hugo', team: 'h')],
  };
  final reports = <String, FinancialReport>{
    'g': sample(),
    'h': FinancialReport(asOf: day, cash: 220, members: const {}),
  };
  final reportGates = <String, Completer<FinancialReport>>{};
  final playerGates = <String?, Completer<List<Player>>>{};
  bool reportError = false;
  bool playerError = false;
  int reportReads = 0;
  int playerReads = 0;
  late ProviderContainer scope;
  late GoRouter router;
  void identity({List<String> roles = const ['MEMBER'], bool expired = false}) {
    service.protectedGroups.add('g');
    service.identity = {
      'group_id': 'g',
      'expires_at': expired ? '2000-01-01T00:00:00Z' : '2099-01-01T00:00:00Z',
      'account': {'id': 'qa', 'roles': roles},
    };
  }

  Future<void> mount(
    WidgetTester tester, {
    double width = 393,
    double scale = 1,
    bool dark = false,
    String? group = 'g',
    bool realLedger = false,
  }) async {
    tester.view.physicalSize = Size(width, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    scope = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        activeTeamIdProvider.overrideWith(
          () => ActiveTeamIdNotifier(initialValue: group),
        ),
        sharedServiceProvider.overrideWithValue(service),
        playersListProvider.overrideWith(() => GroupPlayers(this)),
        financeRepositoryProvider.overrideWithValue(ledger),
        if (!realLedger)
          financialReportProvider.overrideWith((ref) async {
            final id = ref.watch(activeTeamIdProvider);
            reportReads++;
            if (reportGates[id] != null) return await reportGates[id]!.future;
            if (reportError) throw StateError('private report failure');
            return reports[id] ?? sample();
          }),
      ],
    );
    addTearDown(scope.dispose);
    addTearDown(service.dispose);
    router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const FinancesScreen()),
        GoRoute(
          path: '/seances/:id/finances',
          builder: (_, s) =>
              Scaffold(body: Text('Point ${s.pathParameters['id']}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('sport_capture'),
        child: UncontrolledProviderScope(
          container: scope,
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
            routerConfig: router,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
          ),
        ),
      ),
    );
    await frames(tester);
  }
}

Future<void> frames(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 20));
  }
}

Finder row(String id) => find.byKey(ValueKey('member-$id'));
Finder inRow(String id, Finder target) =>
    find.descendant(of: row(id), matching: target);
Finder filter(String name) => find.byKey(Key('finance_filter_$name'));
Finder amount(String text) => find.byWidgetPredicate(
  (w) =>
      w is Text &&
      w.data?.replaceAll(RegExp(r'\s'), '') ==
          text.replaceAll(RegExp(r'\s'), ''),
);
Finder cashAmount(String text) => find.descendant(
  of: find.ancestor(
    of: find.text('Caisse du groupe'),
    matching: find.byType(AppCard),
  ),
  matching: amount(text),
);
Future<void> reveal(
  WidgetTester tester,
  Finder target, {
  bool sheet = false,
}) async {
  final root = sheet
      ? find.byKey(const Key('finance_member_detail'))
      : find.byKey(const Key('finance_members_list'));
  final scroll = root.evaluate().isNotEmpty
      ? find.descendant(of: root, matching: find.byType(Scrollable)).first
      : find.byType(Scrollable).first;
  final position = tester.state<ScrollableState>(scroll).position;
  if (target.evaluate().isEmpty) {
    position.jumpTo(0);
    await frames(tester);
  }
  if (target.evaluate().isNotEmpty) {
    final object = tester.renderObject(target);
    final offset = RenderAbstractViewport.of(object)
        .getOffsetToReveal(object, 0)
        .offset;
    position.jumpTo(
      offset.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
    await tester.pump();
    position.jumpTo(
      position.pixels.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
    await frames(tester);
  }
  for (var i = 0; i < 45 && target.hitTestable().evaluate().isEmpty; i++) {
    position.jumpTo(
      (position.pixels + 180).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      ),
    );
    await frames(tester);
  }
  expect(target, findsOneWidget);
  expect(target.hitTestable(), findsOneWidget);
}

Future<void> tap(WidgetTester tester, Finder target) async {
  await reveal(tester, target);
  await tester.tap(target);
  await frames(tester);
}

void main() {
  setUpAll(initializeV2Fonts);
  late FinanceFixture f;
  setUp(() => f = FinanceFixture());
  testWidgets('FG02 real counters, foreign excluded, overlapping balances', (
    tester,
  ) async {
    await f.mount(tester);
    await captureSport(tester, 'finance-overview-393-100-light');
    for (final label in [
      'Tous (7)',
      'À régulariser (3)',
      'À jour (3)',
      'En avance (2)',
    ]) {
      await reveal(tester, find.text(label));
    }
    await reveal(tester, row('Claire'));
    expect(inRow('Claire', find.text('Reste à régler : 20 F')), findsOneWidget);
    expect(inRow('Claire', find.text('Avance : +100 F')), findsOneWidget);
    await captureSport(tester, 'finance-mixed-card-393-100-light');
    expect(row('Foreign'), findsNothing);
    await reveal(tester, row('Boris'));
    expect(inRow('Boris', find.text('Membre archivé')), findsOneWidget);
  });
  for (final e in {
    'toSettle': ['Boris', 'Claire', 'Émile'],
    'upToDate': ['Alice', 'Fanny', 'Hélène'],
    'inAdvance': ['Claire', 'Diane'],
  }.entries) {
    testWidgets('FG03 filter ${e.key}', (tester) async {
      await f.mount(tester);
      await tap(tester, filter(e.key));
      for (final id in e.value) {
        await reveal(tester, row(id));
      }
      for (final id in [
        'Alice',
        'Boris',
        'Claire',
        'Diane',
        'Émile',
        'Fanny',
        'Hélène',
      ]) {
        if (!e.value.contains(id)) expect(row(id), findsNothing);
      }
      expect(f.ledger.writes, 0);
    });
  }
  testWidgets(
    'FG03 search intersects filter without changing counters or cash',
    (tester) async {
      await f.mount(tester);
      await tap(tester, filter('toSettle'));
      await reveal(tester, find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'EMILE');
      await frames(tester);
      await reveal(tester, row('Émile'));
      expect(row('Claire'), findsNothing);
      await reveal(tester, filter('toSettle'));
      expect(find.text('À régulariser (3)'), findsOneWidget);
      await reveal(tester, cashAmount('18 500 F'));
      expect(cashAmount('18 500 F'), findsOneWidget);
    },
  );
  testWidgets('FG03 nickname, empty state and reset', (tester) async {
    await f.mount(tester);
    await tap(tester, filter('inAdvance'));
    await reveal(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'reine');
    await frames(tester);
    await reveal(tester, row('Claire'));
    expect(row('Diane'), findsNothing);
    await reveal(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'introuvable');
    await frames(tester);
    expect(
      find.text('Aucun membre ne correspond à cette recherche et à ce filtre.'),
      findsOneWidget,
    );
    await tap(tester, find.text('Réinitialiser les filtres'));
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(find.text('Tous (7)'), findsOneWidget);
  });
  testWidgets('FG03 filter selection is accessible and keyboard usable', (
    tester,
  ) async {
    await f.mount(tester);
    await reveal(tester, filter('toSettle'));
    var focused = false;
    for (var i = 0; i < 30 && !focused; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await frames(tester);
      final e = filter('toSettle').evaluate().first;
      FocusManager.instance.primaryFocus?.context?.visitAncestorElements((a) {
        if (a == e) focused = true;
        return true;
      });
    }
    expect(focused, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await frames(tester);
    expect(
      tester
          .getSemantics(filter('toSettle'))
          .getSemanticsData()
          .hasFlag(SemanticsFlag.isSelected),
      isTrue,
    );
  });
  for (final cash in [0, -500, 999999999999]) {
    testWidgets('FG04 exact cash $cash', (tester) async {
      f.reports['g'] = FinancialReport(
        asOf: day,
        cash: cash,
        members: const {},
      );
      await f.mount(tester);
      expect(
        cashAmount('${cash < 0 ? '−' : ''}${cash.abs()} F'),
        findsOneWidget,
      );
    });
  }
  testWidgets('FG04 detail exposes unnetted accounts and opening balance', (
    tester,
  ) async {
    f.reports['g'] = FinancialReport(
      asOf: day,
      cash: 0,
      openingDate: day,
      members: const {
        'Claire': MemberFinancialPosition(
          contributionsPaid: 200,
          contributionsExpected: 100,
          openingContributionBalance: 30,
          openingPenaltyDebt: 20,
        ),
      },
    );
    await f.mount(tester);
    await tap(tester, row('Claire'));
    expect(find.byKey(const Key('finance_member_detail')), findsOneWidget);
    for (final label in [
      'Cotisations attendues',
      'Pénalités attribuées',
      'Reste à régler',
      'Report initial',
    ]) {
      await reveal(tester, find.text(label), sheet: true);
    }
    expect(
      find.text('L’avance de cotisation ne règle pas les pénalités.'),
      findsOneWidget,
    );
  });
  testWidgets('FG04 penalty credit never hides contribution debt', (
    tester,
  ) async {
    await f.mount(tester);
    await tap(tester, row('Émile'));
    await reveal(tester, find.text('Crédit de pénalités'), sheet: true);
    expect(find.text('Crédit de pénalités'), findsOneWidget);
    await reveal(tester, find.text('Reste à régler'), sheet: true);
    expect(
      find.descendant(
        of: find.byKey(const Key('finance_member_detail')),
        matching: amount('50 F'),
      ),
      findsWidgets,
    );
  });
  testWidgets('FG10 finance title remains whole at 320/200', (tester) async {
    await f.mount(tester, width: 320, scale: 2);
    final p = tester.renderObject<RenderParagraph>(
      find.text('Finances du groupe'),
    );
    final painter = TextPainter(
      text: p.text,
      textDirection: p.textDirection,
      textScaler: p.textScaler,
    )..layout(maxWidth: p.size.width);
    expect(p.didExceedMaxLines, isFalse);
    expect(p.size.height, greaterThanOrEqualTo(painter.height - 1));
    painter.dispose();
  });
  testWidgets('FG05 incomplete never calls a member up to date', (
    tester,
  ) async {
    f.reports['g'] = sample(complete: false);
    await f.mount(tester);
    await reveal(tester, filter('upToDate'));
    expect(find.text('À jour (0)'), findsOneWidget);
    await tap(tester, filter('upToDate'));
    expect(find.text('Aucun membre pour ce filtre.'), findsOneWidget);
    await tap(tester, filter('all'));
    await reveal(tester, row('Alice'));
    expect(inRow('Alice', find.text('À compléter')), findsOneWidget);
    expect(inRow('Alice', find.text('À jour')), findsNothing);
  });
  testWidgets(
    'FG05 data refresh recomputes counters and preserves selected filter',
    (tester) async {
      await f.mount(tester);
      await tap(tester, filter('upToDate'));
      f.reports['g'] = sample(complete: false);
      f.scope.invalidate(financialReportProvider);
      await frames(tester);
      expect(find.text('À jour (0)'), findsOneWidget);
      expect(find.text('Aucun membre pour ce filtre.'), findsOneWidget);
    },
  );
  for (final source in ['report', 'players']) {
    for (final loading in [false, true]) {
      testWidgets('FG06 $source loading=$loading', (tester) async {
        if (source == 'report') {
          f.reportError = !loading;
          if (loading) f.reportGates['g'] = Completer<FinancialReport>();
        } else {
          f.playerError = !loading;
          if (loading) f.playerGates['g'] = Completer<List<Player>>();
        }
        await f.mount(tester);
        expect(find.textContaining('private'), findsNothing);
        expect(filter('all'), findsNothing);
        if (loading) {
          expect(find.byType(CircularProgressIndicator), findsWidgets);
        } else {
          f
            ..reportError = false
            ..playerError = false;
          await tester.tap(find.text('Réessayer'));
          await frames(tester);
          expect(filter('all'), findsOneWidget);
        }
      });
    }
  }
  for (final source in ['report', 'players']) {
    testWidgets(
      'FG06 known $source error is actionable while other source loads',
      (tester) async {
        if (source == 'report') {
          f.reportError = true;
          f.playerGates['g'] = Completer<List<Player>>();
        } else {
          f.playerError = true;
          f.reportGates['g'] = Completer<FinancialReport>();
        }
        await f.mount(tester);
        expect(find.text('Réessayer'), findsOneWidget);
        expect(find.textContaining('private'), findsNothing);
      },
    );
  }
  testWidgets(
    'FG06 modal known error remains actionable while roster reloads',
    (tester) async {
      await f.mount(tester);
      await tap(tester, row('Claire'));
      f.playerGates['g'] = Completer<List<Player>>();
      f.reportError = true;
      f.scope.invalidate(playersListProvider);
      f.scope.invalidate(financialReportProvider);
      await frames(tester);
      expect(find.text('Impossible de charger ce détail.'), findsOneWidget);
      expect(find.textContaining('private'), findsNothing);
    },
  );
  testWidgets('FG08 open detail reads fresh balances', (tester) async {
    await f.mount(tester);
    await tap(tester, row('Claire'));
    f.reports['g'] = FinancialReport(
      asOf: day,
      cash: 18500,
      members: const {
        'Claire': MemberFinancialPosition(
          contributionsPaid: 100,
          contributionsExpected: 100,
        ),
      },
    );
    f.scope.invalidate(financialReportProvider);
    await frames(tester);
    expect(
      find.descendant(
        of: find.byKey(const Key('finance_member_detail')),
        matching: amount('20 F'),
      ),
      findsNothing,
    );
    await reveal(tester, find.text('Reste à régler'), sheet: true);
    expect(
      find.descendant(
        of: find.byKey(const Key('finance_member_detail')),
        matching: amount('0 F'),
      ),
      findsWidgets,
    );
  });
  testWidgets('FG07 removed member disappears from open detail', (
    tester,
  ) async {
    await f.mount(tester);
    await tap(tester, row('Claire'));
    f.members['g']!.removeWhere((p) => p.id == 'Claire');
    f.scope.invalidate(playersListProvider);
    await frames(tester);
    expect(find.text('Membre indisponible'), findsOneWidget);
    expect(find.text('Claire'), findsNothing);
  });
  testWidgets('FG06 period error actionable while report loads', (
    tester,
  ) async {
    f.reportGates['g'] = Completer<FinancialReport>();
    f.ledger.periodsError = true;
    await f.mount(tester);
    await tester.tap(find.byTooltip('Échéances du groupe'));
    await frames(tester);
    expect(find.text('Impossible de charger les échéances.'), findsOneWidget);
    f.ledger.periodsError = false;
    await tester.tap(find.text('Réessayer'));
    await frames(tester);
    f.reportGates['g']!.complete(sample());
    await frames(tester);
    expect(find.textContaining('Encaissé'), findsOneWidget);
  });
  testWidgets('FG06 cached report hidden during reload', (tester) async {
    await f.mount(tester);
    f.reportGates['g'] = Completer<FinancialReport>();
    f.scope.invalidate(financialReportProvider);
    await frames(tester);
    expect(cashAmount('18 500 F'), findsNothing);
    expect(row('Alice'), findsNothing);
    f.reportGates['g']!.completeError(StateError('private cached error'));
    await frames(tester);
    expect(find.textContaining('private'), findsNothing);
  });
  for (final source in ['points', 'pending']) {
    testWidgets('FG06 retry real $source source', (tester) async {
      f.ledger.pointsError = source == 'points';
      f.ledger.pendingError = source == 'pending';
      await f.mount(tester, realLedger: true);
      f.ledger.pointsError = false;
      f.ledger.pendingError = false;
      await tester.tap(find.text('Réessayer'));
      await frames(tester);
      expect(cashAmount('50 F'), findsOneWidget);
    });
  }
  testWidgets(
    'FG07 group switch resets search and filter, ignores late report',
    (tester) async {
      await f.mount(tester);
      await tap(tester, filter('inAdvance'));
      await reveal(tester, find.byType(TextField));
      await tester.enterText(find.byType(TextField), 'Claire');
      await frames(tester);
      f.reportGates['g'] = Completer<FinancialReport>();
      f.scope.invalidate(financialReportProvider);
      await frames(tester);
      f.scope.read(activeTeamIdProvider.notifier).state = 'h';
      await frames(tester);
      expect(find.text('Tous (1)'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(cashAmount('220 F'), findsOneWidget);
      f.reportGates['g']!.complete(sample(cash: 999));
      await frames(tester);
      expect(cashAmount('999 F'), findsNothing);
      await reveal(tester, row('Hugo'));
    },
  );
  for (final sheet in ['detail', 'periods']) {
    testWidgets('FG07 open $sheet never mixes groups', (tester) async {
      await f.mount(tester);
      if (sheet == 'detail') {
        await tap(tester, row('Claire'));
      } else {
        await tester.tap(find.byTooltip('Échéances du groupe'));
        await frames(tester);
      }
      f.scope.read(activeTeamIdProvider.notifier).state = 'h';
      await frames(tester);
      expect(find.text('Le groupe actif a changé.'), findsOneWidget);
      expect(find.text('Nouvelle échéance'), findsNothing);
      expect(find.text('Claire'), findsNothing);
      expect(find.text('Report initial'), findsNothing);
    });
  }
  testWidgets('FG07 late roster never leaks foreign data', (tester) async {
    f.playerGates['g'] = Completer<List<Player>>();
    await f.mount(tester);
    f.scope.read(activeTeamIdProvider.notifier).state = 'h';
    await frames(tester);
    f.playerGates['g']!.complete([member('Alice')]);
    await frames(tester);
    expect(row('Alice'), findsNothing);
    await reveal(tester, row('Hugo'));
  });
  testWidgets('FG07 no group no finance or roster read', (tester) async {
    await f.mount(tester, group: null);
    expect(f.reportReads, 0);
    expect(f.playerReads, 0);
    expect(find.text('Sélectionner un groupe'), findsOneWidget);
  });
  testWidgets('FG08 saved point refreshes cash and counters', (tester) async {
    await f.mount(tester, realLedger: true);
    await reveal(tester, filter('toSettle'));
    expect(find.text('À régulariser (1)'), findsOneWidget);
    await f.scope
        .read(financialPointSaverProvider)
        .save(
          'g',
          'period',
          FinancialPoint(
            playedAt: day,
            rate: 100,
            lines: const [FinancialLine(memberId: 'Alice', contribution: 100)],
          ),
        );
    await frames(tester);
    expect(find.text('À régulariser (0)'), findsOneWidget);
    await reveal(tester, cashAmount('100 F'));
    expect(cashAmount('100 F'), findsOneWidget);
  });
  testWidgets('FG08 old refresh cannot invalidate a new group', (tester) async {
    f.identity(roles: ['TR']);
    f.service.gate = Completer<void>();
    await f.mount(tester);
    final indicator = tester.state<RefreshIndicatorState>(
      find.byType(RefreshIndicator).first,
    );
    late Future<void> refresh;
    await tester.runAsync(() async {
      refresh = indicator.widget.onRefresh();
    });
    f.scope.read(activeTeamIdProvider.notifier).state = 'h';
    await frames(tester);
    final reads = f.reportReads;
    f.service.gate!.complete();
    await tester.runAsync(() => refresh);
    await frames(tester);
    expect(f.reportReads, reads);
    expect(find.textContaining('private'), findsNothing);
    expect(cashAmount('220 F'), findsOneWidget);
  });
  for (final roles in [
    <String>['MEMBER'],
    <String>['TR'],
    <String>['ADMIN'],
  ]) {
    testWidgets('FG09 current financial permission $roles', (tester) async {
      f.identity(roles: roles);
      await f.mount(tester);
      await tester.tap(find.byTooltip('Échéances du groupe'));
      await frames(tester);
      expect(
        find.text('Nouvelle échéance'),
        roles.contains('TR') ? findsOneWidget : findsNothing,
      );
      if (roles.contains('TR')) {
        f.identity(roles: ['TR'], expired: true);
        f.scope.read(sharedStatusProvider.notifier).refresh();
        await frames(tester);
        expect(find.text('Nouvelle échéance'), findsNothing);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      f.scope.dispose();
      await tester.pump();
    });
  }
  for (final changed in ['group', 'permission']) {
    testWidgets('FG09 stale create callback after $changed change is ignored', (
      tester,
    ) async {
      f.identity(roles: ['TR']);
      await f.mount(tester);
      await tester.tap(find.byTooltip('Échéances du groupe'));
      await frames(tester);
      final callback = tester
          .widget<PrimaryButton>(
            find.widgetWithText(PrimaryButton, 'Nouvelle échéance'),
          )
          .onPressed!;
      if (changed == 'group') {
        f.scope.read(activeTeamIdProvider.notifier).state = 'h';
      } else {
        f.identity(roles: ['TR'], expired: true);
        f.scope.read(sharedStatusProvider.notifier).refresh();
      }
      callback();
      await frames(tester);
      expect(find.byType(DatePickerDialog), findsNothing);
      expect(f.ledger.writes, 0);
      await tester.pumpWidget(const SizedBox.shrink());
      f.scope.dispose();
      await tester.pump();
    });
  }
  testWidgets('FG09 existing period opens common financial route', (
    tester,
  ) async {
    f.identity();
    await f.mount(tester);
    await tester.tap(find.byTooltip('Échéances du groupe'));
    await frames(tester);
    await tester.tap(find.textContaining('Encaissé'));
    await tester.pumpAndSettle();
    expect(find.text('Point period-g'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    f.scope.dispose();
    await tester.pump();
  });
  testWidgets('FG03 empty group remains explicit', (tester) async {
    f.members['g'] = [];
    f.reports['g'] = FinancialReport(asOf: day, cash: 0, members: const {});
    await f.mount(tester);
    expect(find.text('Tous (0)'), findsOneWidget);
    expect(find.text('Aucun membre dans ce groupe.'), findsOneWidget);
  });
  for (final width in [320.0, 393.0, 1440.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final dark in [false, true]) {
        testWidgets('FG10 $width/$scale/$dark', (tester) async {
          f.members['g'] = [
            member(
              'Claire',
              name: 'Jean-Baptiste de La Fontaine',
              nick: 'Capitaine des mercredis soir',
            ),
          ];
          f.reports['g'] = FinancialReport(
            asOf: day,
            cash: 999999999999,
            openingDate: day,
            members: const {
              'Claire': MemberFinancialPosition(
                contributionsPaid: 999999999999,
                contributionsExpected: 100,
                penaltiesExpected: 888888888888,
              ),
            },
            pendingPeriods: [
              PendingFinancialPeriod(sessionId: 'missing', date: day),
            ],
          );
          await f.mount(tester, width: width, scale: scale, dark: dark);
          await reveal(tester, filter('all'));
          expect(tester.takeException(), isNull);
          expect(
            tester.getSize(filter('all')).height,
            greaterThanOrEqualTo(48),
          );
          await captureSport(tester, 'finance-filters-$width-$scale-$dark');
          await reveal(tester, row('Claire'));
          expect(tester.takeException(), isNull);
          expect(
            tester.getSize(row('Claire')).height,
            greaterThanOrEqualTo(48),
          );
          for (final e
              in find
                  .descendant(of: row('Claire'), matching: find.byType(Text))
                  .evaluate()) {
            final t = e.widget as Text;
            expect(t.maxLines, isNull);
            final p = e.renderObject! as RenderParagraph;
            expect(p.didExceedMaxLines, isFalse);
            for (final m in RegExp('[A-Za-zÀ-ÿ]+').allMatches(t.data ?? '')) {
              final painter = TextPainter(
                text: TextSpan(text: m.group(0), style: p.text.style),
                textDirection: TextDirection.ltr,
                textScaler: p.textScaler,
              )..layout();
              if (painter.width <= p.size.width) {
                expect(
                  p.getBoxesForSelection(
                    TextSelection(baseOffset: m.start, extentOffset: m.end),
                  ),
                  hasLength(1),
                  reason: 'Mot cassé ${m.group(0)}',
                );
              }
              painter.dispose();
            }
          }
          await captureSport(tester, 'finance-card-$width-$scale-$dark');
          await tap(tester, row('Claire'));
          await reveal(tester, find.text('Reste à régler'), sheet: true);
          expect(tester.takeException(), isNull);
          await captureSport(tester, 'finance-detail-$width-$scale-$dark');
        });
      }
    }
  }
}
