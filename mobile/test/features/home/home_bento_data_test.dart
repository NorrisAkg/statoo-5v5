import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/finance/application/finance_providers.dart';
import 'package:statoo/features/finance/data/finance_repository.dart';
import 'package:statoo/features/finance/domain/financial_point.dart';
import 'package:statoo/features/finance/domain/financial_report.dart';
import 'package:statoo/features/home/presentation/home_screen.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/players/domain/player.dart';
import 'package:statoo/features/ranking/application/ranking_providers.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';
import 'package:statoo/features/settings/application/home_preferences.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/shared/data/shared_service.dart';
import 'package:statoo/features/stats/application/stats_providers.dart';
import 'package:statoo/features/stats/domain/group_totals.dart';
import 'package:statoo/features/team/application/team_provider.dart';
import 'package:statoo/features/team/domain/team_info.dart';

import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart';

const group = '#13120987';
const other = '#99887766';
final day = DateTime(2020);
Player member(String id, {bool active = true, String team = group}) => Player(
  id: id,
  teamId: team,
  name: id,
  createdAt: day,
  updatedAt: day,
  isActive: active,
);
SessionSummaryItem game(
  String id, {
  bool closed = true,
  bool tournament = false,
}) => SessionSummaryItem(
  session: Session(
    id: id,
    playedAt: day,
    status: closed ? SessionStatus.closed : SessionStatus.draft,
    sessionType: tournament ? SessionType.tournament3 : SessionType.classic2,
    scoreA: 0,
    scoreB: 0,
  ),
  playerCount: 6,
);
FinancialReport report({int cash = 18500, bool complete = true}) =>
    FinancialReport(
      asOf: day,
      cash: cash,
      members: const {
        'Alice': MemberFinancialPosition(
          contributionsPaid: 50,
          contributionsExpected: 100,
        ),
        'Boris': MemberFinancialPosition(contributionsExpected: 100),
        'Claire': MemberFinancialPosition(
          contributionsPaid: 200,
          contributionsExpected: 100,
          penaltiesExpected: 20,
        ),
        'Diane': MemberFinancialPosition(
          contributionsPaid: 100,
          contributionsExpected: 100,
          penaltiesPaid: 50,
        ),
        'Foreign': MemberFinancialPosition(contributionsExpected: 999),
      },
      pendingPeriods: complete
          ? const []
          : [PendingFinancialPeriod(sessionId: 'missing', date: day)],
    );

class HiddenMvp extends HomePreferences {
  @override
  Future<bool> build() async => false;
}

class HubTeam extends TeamInfoNotifier {
  @override
  Future<TeamInfo?> build() async {
    final id = ref.watch(activeTeamIdProvider);
    return id == null
        ? null
        : TeamInfo(id: id, name: 'Statoo QA — Five du mercredi');
  }
}

class HubPlayers extends PlayersNotifier {
  HubPlayers(this.fixture);
  final HubFixture fixture;
  @override
  Future<List<Player>> build() async {
    final id = ref.watch(activeTeamIdProvider);
    if (fixture.playerPending != null) {
      return await fixture.playerPending!.future;
    }
    if (fixture.playerError) throw StateError('players failure');
    return fixture.members[id] ?? [];
  }
}

class HubLedger extends FinanceRepository {
  HubLedger(super.database, super.shared);
  bool pointsError = false;
  bool pendingError = false;
  int pointReads = 0;
  FinancialPoint point = FinancialPoint(
    playedAt: day,
    rate: 100,
    lines: const [FinancialLine(memberId: 'Alice', contribution: 50)],
  );
  @override
  Future<List<FinancialPoint>> allPoints(String group) async {
    pointReads++;
    if (pointsError) throw StateError('ledger unavailable');
    return [point];
  }

  @override
  Future<List<PendingFinancialPeriod>> pendingPeriods(
    String group, {
    required DateTime asOf,
    DateTime? since,
  }) async {
    if (pendingError) throw StateError('pending unavailable');
    return [];
  }

  @override
  Future<void> savePoint(
    String group,
    String session,
    FinancialPoint value, {
    String reason = '',
  }) async {
    point = value;
  }
}

class HubFixture {
  final service = SharedService(AppDatabase.instance);
  late final ledger = HubLedger(AppDatabase.instance, service);
  final members = <String, List<Player>>{
    group: [
      member('Alice'),
      member('Boris', active: false),
      member('Claire'),
      member('Diane'),
      member('Foreign', team: other),
    ],
    other: [member('Other', team: other)],
  };
  final games = <String, List<SessionSummaryItem>>{
    group: [
      game('classic'),
      game('tournament', tournament: true),
      game('draft', closed: false),
      game('waiting', closed: false),
    ],
    other: [game('b-closed')],
  };
  final reports = <String, FinancialReport>{
    group: report(),
    other: report(cash: 220),
  };
  final pending = <String, Completer<FinancialReport>>{};
  final reads = <String, int>{};
  bool financialError = false;
  bool playerError = false;
  bool sessionError = false;
  Completer<List<Player>>? playerPending;
  Completer<List<SessionSummaryItem>>? sessionPending;
  late ProviderContainer scope;
  bool scopeCreated = false;
  late GoRouter router;
  void identity({
    String id = group,
    List<String> roles = const ['TR'],
    bool expired = false,
    bool shared = false,
  }) {
    service.protectedGroups.add(id);
    service.identity = {
      'group_id': id,
      'expires_at': expired ? '2000-01-01T00:00:00Z' : '2099-01-01T00:00:00Z',
      'account': {'id': 'qa', 'roles': roles, 'shared': shared},
    };
  }

  Future<void> mount(
    WidgetTester tester, {
    String? initial = group,
    double width = 393,
    double scale = 1,
    bool dark = false,
    bool realLedger = false,
  }) async {
    tester.view.physicalSize = Size(width, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    scope = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        activeTeamIdProvider.overrideWith(
          () => ActiveTeamIdNotifier(initialValue: initial),
        ),
        activeTeamProvider.overrideWith(HubTeam.new),
        sharedServiceProvider.overrideWithValue(service),
        playersListProvider.overrideWith(() => HubPlayers(this)),
        allSessionsProvider.overrideWith((ref) async {
          final id = ref.watch(activeTeamIdProvider);
          if (sessionPending != null) return await sessionPending!.future;
          if (sessionError) throw StateError('sessions failure');
          return games[id] ?? [];
        }),
        sessionsListProvider.overrideWith((ref) async => []),
        activeDraftSessionProvider.overrideWith((ref) async => null),
        for (final id in [
          'classic',
          'tournament',
          'draft',
          'waiting',
          'b-closed',
        ])
          sessionParticipantsProvider(id).overrideWith((ref) async => []),
        standingsProvider.overrideWith((ref) async => []),
        playerOfTheMonthProvider.overrideWith((ref) async => null),
        showPlayerOfMonthProvider.overrideWith(HiddenMvp.new),
        groupTotalsProvider.overrideWith(
          (ref) async => const GroupTotals.empty(),
        ),
        financeRepositoryProvider.overrideWithValue(ledger),
        if (!realLedger)
          financialReportProvider.overrideWith((ref) async {
            final id = ref.watch(activeTeamIdProvider);
            if (id == null) throw StateError('no group read');
            reads[id] = (reads[id] ?? 0) + 1;
            if (pending[id] != null) return await pending[id]!.future;
            if (financialError) throw StateError('cash failure');
            return reports[id] ?? report();
          }),
      ],
    );
    scopeCreated = true;
    addTearDown(scope.dispose);
    addTearDown(service.dispose);
    router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
        for (final path in [
          '/joueurs',
          '/seances',
          '/finances',
          '/groupe-partage',
          '/stats',
        ])
          GoRoute(
            path: path,
            builder: (_, state) =>
                Scaffold(body: Text('Destination ${state.uri.path}')),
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
    await tester.pumpAndSettle();
  }
}

Finder tile(String name) => find.byKey(Key('home_bento_${name}_tile'));
Finder inside(String name, Finder target) =>
    find.descendant(of: tile(name), matching: target);
Future<void> reveal(WidgetTester tester, Finder target) async {
  final scrollable = find
      .descendant(
        of: find.byType(ListView).first,
        matching: find.byType(Scrollable),
      )
      .first;
  final position = tester.state<ScrollableState>(scrollable).position;
  if (target.evaluate().isNotEmpty) {
    final object = tester.renderObject(target);
    final offset = RenderAbstractViewport.of(object)
        .getOffsetToReveal(object, 0)
        .offset;
    position.jumpTo(
      offset.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
    await tester.pump();
    // Lazy children can refine maxScrollExtent after the first layout.
    position.jumpTo(
      position.pixels.clamp(position.minScrollExtent, position.maxScrollExtent),
    );
    await tester.pumpAndSettle();
  }
  for (
    var attempt = 0;
    attempt < 40 && target.hitTestable().evaluate().isEmpty;
    attempt++
  ) {
    position.jumpTo(
      (position.pixels + 200).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      ),
    );
    await tester.pumpAndSettle();
  }
  expect(
    target,
    findsOneWidget,
    reason: 'Le Bento doit exposer la synthèse demandée',
  );
  expect(target.hitTestable(), findsOneWidget);
}

Future<void> press(WidgetTester tester, Finder target) async {
  await reveal(tester, target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

String cashText(WidgetTester tester) {
  final cash = inside('finances', find.byKey(const Key('home_bento_cash')));
  expect(cash, findsOneWidget, reason: 'La caisse réelle doit être affichée');
  return tester.widget<Text>(cash).data!.replaceAll(RegExp(r'\s'), '');
}

void main() {
  setUpAll(initializeV2Fonts);
  late HubFixture f;
  setUp(() => f = HubFixture());
  // Dispose timers before Flutter 3.47 verifies the fake-async invariants.
  void testHubWidgets(String name, WidgetTesterCallback callback) {
    testWidgets(name, (tester) async {
      try {
        await callback(tester);
      } finally {
        await tester.pumpWidget(const SizedBox.shrink());
        if (f.scopeCreated) f.scope.dispose();
        await tester.pump();
      }
    });
  }

  testHubWidgets('B01/02 four scoped summaries and real balances', (
    tester,
  ) async {
    f.identity();
    await f.mount(tester);
    await reveal(tester, tile('players'));
    expect(inside('players', find.text('3')), findsOneWidget);
    expect(inside('sessions', find.text('2')), findsOneWidget);
    await reveal(tester, tile('finances'));
    expect(cashText(tester), '18500F');
    expect(inside('finances', find.text('3 à régulariser')), findsOneWidget);
    expect(inside('shared', find.text(group)), findsOneWidget);
    expect(inside('shared', find.text('Trésorier')), findsOneWidget);
    await captureSport(tester, 'bento-normal-393-100-clair');
  });
  for (final cash in [0, -12345, 999999999999]) {
    testHubWidgets('B03 exact cash $cash', (tester) async {
      f.reports[group] = FinancialReport(
        asOf: day,
        cash: cash,
        members: const {},
      );
      await f.mount(tester);
      await reveal(tester, tile('finances'));
      expect(cashText(tester), '${cash}F');
      expect(inside('finances', find.text('0 à régulariser')), findsOneWidget);
    });
  }
  testHubWidgets(
    'B04 missing points are provisional, never falsely up to date',
    (tester) async {
      f.reports[group] = FinancialReport(
        asOf: day,
        cash: 0,
        members: const {},
        pendingPeriods: [
          PendingFinancialPeriod(sessionId: 'missing', date: day),
        ],
      );
      await f.mount(tester);
      await reveal(tester, tile('finances'));
      expect(
        inside('finances', find.textContaining('Provisoire')),
        findsOneWidget,
      );
      expect(
        inside('finances', find.textContaining('1 point')),
        findsOneWidget,
      );
      expect(inside('finances', find.text('0 à régulariser')), findsNothing);
      expect(
        inside('finances', find.text('Soldes à compléter')),
        findsOneWidget,
      );
    },
  );
  for (final source in ['players', 'sessions', 'finances']) {
    for (final loading in [false, true]) {
      testHubWidgets('B05 $source loading=$loading', (tester) async {
        if (source == 'players') {
          f.playerError = !loading;
          if (loading) f.playerPending = Completer<List<Player>>();
        }
        if (source == 'sessions') {
          f.sessionError = !loading;
          if (loading) f.sessionPending = Completer<List<SessionSummaryItem>>();
        }
        if (source == 'finances') {
          f.financialError = !loading;
          if (loading) f.pending[group] = Completer<FinancialReport>();
        }
        await f.mount(tester);
        await reveal(tester, tile(source));
        expect(
          inside(source, find.text(loading ? 'Chargement…' : '—')),
          findsWidgets,
        );
        expect(inside(source, find.text('0')), findsNothing);
        if (!loading) {
          f
            ..playerError = false
            ..sessionError = false
            ..financialError = false;
          await press(tester, find.byKey(Key('home_bento_${source}_retry')));
          expect(inside(source, find.text('—')), findsNothing);
        }
      });
    }
  }
  for (final source in ['points', 'pending']) {
    testHubWidgets('B05 retry reloads canonical finance $source source', (
      tester,
    ) async {
      f.ledger.pointsError = source == 'points';
      f.ledger.pendingError = source == 'pending';
      await f.mount(tester, realLedger: true);
      await reveal(tester, tile('finances'));
      expect(inside('finances', find.text('—')), findsOneWidget);
      f.ledger.pointsError = false;
      f.ledger.pendingError = false;
      await press(tester, find.byKey(const Key('home_bento_finances_retry')));
      expect(cashText(tester), '50F');
    });
  }
  testHubWidgets('B05 refresh never exposes cached cash while loading/error', (
    tester,
  ) async {
    await f.mount(tester);
    await reveal(tester, tile('finances'));
    expect(cashText(tester), '18500F');
    f.pending[group] = Completer<FinancialReport>();
    f.scope.invalidate(financialReportProvider);
    await tester.pumpAndSettle();
    expect(
      inside('finances', find.byKey(const Key('home_bento_cash'))),
      findsNothing,
    );
    f.pending[group]!.completeError(StateError('refresh failure'));
    await tester.pumpAndSettle();
    expect(
      inside('finances', find.byKey(const Key('home_bento_cash'))),
      findsNothing,
    );
  });
  testHubWidgets('B06 group change ignores old response and role', (
    tester,
  ) async {
    f.identity(roles: ['ADMIN']);
    f.pending[group] = Completer<FinancialReport>();
    await f.mount(tester);
    await reveal(tester, tile('finances'));
    f.service.protectedGroups.add(other);
    f.scope.read(activeTeamIdProvider.notifier).state = other;
    await tester.pumpAndSettle();
    await reveal(tester, tile('finances'));
    expect(cashText(tester), '220F');
    f.pending[group]!.complete(report(cash: 99999));
    await tester.pumpAndSettle();
    expect(cashText(tester), '220F');
    await reveal(tester, tile('shared'));
    expect(inside('shared', find.text('Admin')), findsNothing);
    expect(inside('shared', find.text(group)), findsNothing);
  });
  for (final kind in [
    'local',
    'protected',
    'expired',
    'foreign',
    'readonly',
    'multi',
    'unknown',
  ]) {
    testHubWidgets('B07 honest identity $kind', (tester) async {
      if (kind == 'protected') f.service.protectedGroups.add(group);
      if (kind == 'expired') f.identity(roles: ['ADMIN'], expired: true);
      if (kind == 'foreign') f.identity(id: other, roles: ['ADMIN']);
      if (kind == 'readonly') f.identity(roles: ['ADMIN'], shared: true);
      if (kind == 'multi') f.identity(roles: ['TR', 'SGA']);
      if (kind == 'unknown') f.identity(roles: ['UNKNOWN']);
      await f.mount(tester);
      await reveal(tester, tile('shared'));
      expect(inside('shared', find.text('Admin')), findsNothing);
      if (kind == 'local' || kind == 'foreign') {
        expect(inside('shared', find.text('Groupe local')), findsOneWidget);
      }
      if (kind == 'protected' || kind == 'expired') {
        expect(
          inside('shared', find.text('Connexion requise')),
          findsOneWidget,
        );
      }
      if (kind == 'readonly') {
        expect(inside('shared', find.text('Lecture seule')), findsOneWidget);
      }
      if (kind == 'multi') {
        expect(
          inside('shared', find.textContaining('Trésorier')),
          findsOneWidget,
        );
        expect(
          inside('shared', find.textContaining('Secrétaire général adjoint')),
          findsOneWidget,
        );
      }
      if (kind == 'unknown') {
        expect(
          inside('shared', find.text('Rôle non disponible')),
          findsOneWidget,
        );
      }
    });
  }
  testHubWidgets('B07 role expiration removes privilege label', (tester) async {
    f.identity(roles: ['ADMIN']);
    await f.mount(tester);
    await reveal(tester, tile('shared'));
    expect(inside('shared', find.text('Admin')), findsOneWidget);
    f.identity(roles: ['ADMIN'], expired: true);
    f.scope.read(sharedStatusProvider.notifier).refresh();
    await tester.pumpAndSettle();
    expect(inside('shared', find.text('Admin')), findsNothing);
    expect(inside('shared', find.text('Connexion requise')), findsOneWidget);
  });
  for (final entry in {
    'players': '/joueurs',
    'sessions': '/seances',
    'finances': '/finances',
    'shared': '/groupe-partage',
  }.entries) {
    testHubWidgets('B08 navigate ${entry.key} without mutation', (
      tester,
    ) async {
      f.identity(roles: ['MEMBER']);
      await f.mount(tester);
      await press(tester, tile(entry.key));
      expect(find.text('Destination ${entry.value}'), findsOneWidget);
    });
  }
  testHubWidgets('B08 copy only the active identifier', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    f.identity();
    await f.mount(tester);
    await press(tester, find.byKey(const Key('home_bento_copy_id')));
    expect(copied, group);
  });
  for (final id in ['#13120987', 'team_1600000000000']) {
    testHubWidgets('B08 exact canonical or historical identifier $id', (
      tester,
    ) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      f.identity(id: id);
      f.members[id] = [member('Alice', team: id)];
      await f.mount(tester, initial: id);
      await reveal(tester, tile('shared'));
      expect(inside('shared', find.text(id)), findsOneWidget);
      await press(tester, find.byKey(const Key('home_bento_copy_id')));
      expect(copied, id);
    });
  }
  testHubWidgets('B08 clipboard denial remains recoverable', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          throw PlatformException(code: 'denied');
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    f.identity();
    await f.mount(tester);
    await press(tester, find.byKey(const Key('home_bento_copy_id')));
    expect(tester.takeException(), isNull);
    expect(find.text('Copie impossible. Réessayez.'), findsOneWidget);
    expect(find.byType(HomeScreen), findsOneWidget);
  });
  testHubWidgets('B09 saved finances refresh the visible hub', (tester) async {
    await f.mount(tester, realLedger: true);
    await reveal(tester, tile('finances'));
    expect(cashText(tester), '50F');
    await f.scope
        .read(financialPointSaverProvider)
        .save(
          group,
          'period',
          FinancialPoint(
            playedAt: day,
            rate: 100,
            lines: const [FinancialLine(memberId: 'Alice', contribution: 100)],
          ),
        );
    await tester.pumpAndSettle();
    expect(cashText(tester), '100F');
    expect(inside('finances', find.text('0 à régulariser')), findsOneWidget);
  });
  testHubWidgets(
    'B09 roster and session invalidations refresh real summaries',
    (tester) async {
      await f.mount(tester);
      await reveal(tester, tile('players'));
      f.members[group]!.add(member('New'));
      f.games[group]!.add(game('new-closed'));
      f.scope.invalidate(playersListProvider);
      f.scope.invalidate(allSessionsProvider);
      await tester.pumpAndSettle();
      expect(inside('players', find.text('4')), findsOneWidget);
      expect(inside('sessions', find.text('3')), findsOneWidget);
    },
  );
  testHubWidgets('B08 statistics shortcut remains available', (tester) async {
    await f.mount(tester);
    await press(tester, find.byKey(const Key('home_stats_link')));
    expect(find.text('Destination /stats'), findsOneWidget);
  });
  testHubWidgets('B10 no group never queries finance or claims zero', (
    tester,
  ) async {
    await f.mount(tester, initial: null);
    await reveal(tester, tile('finances'));
    expect(f.reads, isEmpty);
    expect(
      inside('finances', find.byKey(const Key('home_bento_cash'))),
      findsNothing,
    );
    expect(
      inside('finances', find.text('Sélectionner un groupe')),
      findsOneWidget,
    );
    await tester.tap(tile('finances'));
    await tester.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });
  testHubWidgets('B03 empty loaded group has real zero counts', (tester) async {
    f.members[group] = [];
    f.games[group] = [];
    f.reports[group] = FinancialReport(asOf: day, cash: 0, members: const {});
    await f.mount(tester);
    for (final name in ['players', 'sessions']) {
      await reveal(tester, tile(name));
      expect(inside(name, find.text('0')), findsOneWidget);
    }
    await reveal(tester, tile('finances'));
    expect(cashText(tester), '0F');
  });
  testHubWidgets('B08 keyboard activation opens finance consultation', (
    tester,
  ) async {
    f.identity(roles: ['MEMBER']);
    await f.mount(tester);
    await reveal(tester, tile('finances'));
    var focused = false;
    for (var i = 0; i < 30 && !focused; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final target = tile('finances').evaluate().first;
      FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
        if (e == target) focused = true;
        return true;
      });
    }
    expect(focused, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Destination /finances'), findsOneWidget);
  });
  testHubWidgets('B08 long identifier copied whole without truncation', (
    tester,
  ) async {
    const long = 'team_identifiant_du_groupe_12345678901234567890';
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    f.identity(id: long);
    f.members[long] = [member('Alice', team: long)];
    f.reports[long] = report();
    await f.mount(tester, initial: long, width: 320, scale: 2);
    await press(tester, find.byKey(const Key('home_bento_copy_id')));
    expect(copied, long);
    expect(inside('shared', find.text(long)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final width in [320.0, 393.0, 1440.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final dark in [false, true]) {
        testHubWidgets('B11 hub $width/$scale/$dark', (tester) async {
          f.identity(roles: ['TR', 'SGA']);
          f.reports[group] = report(cash: 999999999999, complete: false);
          await f.mount(tester, width: width, scale: scale, dark: dark);
          for (final name in ['players', 'sessions', 'finances', 'shared']) {
            await reveal(tester, tile(name));
            expect(tester.takeException(), isNull);
            expect(tester.getSize(tile(name)).height, greaterThanOrEqualTo(48));
            for (final e
                in find
                    .descendant(of: tile(name), matching: find.byType(Text))
                    .evaluate()) {
              final text = e.widget as Text;
              expect(text.maxLines, isNull);
              final paragraph = e.renderObject! as RenderParagraph;
              expect(paragraph.didExceedMaxLines, isFalse);
              for (final match in RegExp(
                '[A-Za-zÀ-ÿ]+',
              ).allMatches(text.data ?? '')) {
                final painter = TextPainter(
                  text: TextSpan(
                    text: match.group(0),
                    style: paragraph.text.style,
                  ),
                  textDirection: TextDirection.ltr,
                  textScaler: paragraph.textScaler,
                )..layout();
                if (painter.width <= paragraph.size.width) {
                  expect(
                    paragraph.getBoxesForSelection(
                      TextSelection(
                        baseOffset: match.start,
                        extentOffset: match.end,
                      ),
                    ),
                    hasLength(1),
                    reason: 'Mot cassé : ${match.group(0)} dans $name',
                  );
                }
                painter.dispose();
              }
            }
            if (name == 'finances') expect(cashText(tester), '999999999999F');
            await captureSport(tester, 'bento-$name-$width-$scale-$dark');
          }
        });
      }
    }
  }
}
