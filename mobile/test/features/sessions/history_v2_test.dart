import 'dart:async';

// Keep the API supported by the project's pinned Flutter 3.47 SDK.
// ignore: deprecated_member_use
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
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/sessions/domain/session.dart';
import 'package:statoo/features/sessions/domain/session_summary.dart';
import 'package:statoo/features/sessions/presentation/sessions_screen.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/shared/data/shared_service.dart';
import 'package:statoo/features/team/application/team_provider.dart';
import 'package:statoo/features/team/domain/team_info.dart';

import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart' show initializeV2Fonts;

final date = DateTime(2020, 1, 15, 20, 30);
SessionSummaryItem item(
  String id, {
  bool ranked = true,
  bool live = false,
  bool draft = false,
  bool tournament = false,
  DateTime? at,
}) => SessionSummaryItem(
  session: Session(
    id: id,
    playedAt: at ?? date,
    status: draft || live ? SessionStatus.draft : SessionStatus.closed,
    isRanked: ranked,
    sessionType: tournament ? SessionType.tournament3 : SessionType.classic2,
    scoreA: 5,
    scoreB: 3,
    winsA: 2,
    winsB: 1,
  ),
  playerCount: tournament ? 15 : 10,
  isActiveSession: live,
  totalGoalsAssignedA: 5,
  totalGoalsAssignedB: 3,
);
final List<SessionSummaryItem> samples = [
  item('live', live: true),
  item('paid'),
  item('missing', ranked: false),
  item('tournament', tournament: true),
  item('draft', draft: true),
  item('future', at: DateTime(2200)),
];
FinancialPoint point({bool cancelled = false}) => FinancialPoint(
  playedAt: date,
  rate: 100,
  lines: cancelled
      ? const []
      : const [FinancialLine(memberId: 'p', contribution: 50)],
  cancelled: cancelled,
);

class FinanceClock extends SharedService {
  FinanceClock() : super(AppDatabase.instance);
  @override
  String? get groupId => 'g';
}

class Group extends ActiveTeamIdNotifier {
  Group() : super(initialValue: 'g');
  // Test-only group steering.
  // ignore: use_setters_to_change_properties
  void change(String? id) => state = id;
}

class Team extends TeamInfoNotifier {
  @override
  Future<TeamInfo?> build() async {
    final id = ref.watch(activeTeamIdProvider);
    return id == null
        ? null
        : TeamInfo(id: id, name: 'Statoo QA — Five du mercredi');
  }
}

class Ledger extends FinanceRepository {
  Ledger() : super(AppDatabase.instance, SharedService(AppDatabase.instance));
  Map<String, FinancialPoint> points = {'paid': point()};
  final reads = <String>[];
  bool fail = false;
  bool sportFail = false;
  bool pointsFail = false;
  Completer<Map<String, FinancialPoint>>? gate;
  @override
  Future<Map<String, FinancialPoint>> sessionPoints(String group) async {
    reads.add(group);
    if (gate != null) return await gate!.future;
    if (fail) throw StateError('SECRET');
    return group == 'g' ? points : {};
  }

  @override
  Future<List<FinancialPoint>> allPoints(String group) async {
    if (pointsFail) throw StateError('SECRET POINTS');
    return points.values.toList();
  }
}

Future<void> frames(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 25));
  }
}

class Harness {
  Harness(this.container, this.router, this.ledger);
  final ProviderContainer container;
  final GoRouter router;
  final Ledger ledger;
}

Future<Harness> mount(
  WidgetTester tester, {
  List<SessionSummaryItem>? data,
  Ledger? ledger,
  bool write = true,
  double width = 393,
  double scale = 1,
  bool dark = true,
  Completer<List<SessionSummaryItem>>? gate,
  bool sportError = false,
  SharedService? shared,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 852);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final l = (ledger ?? Ledger())..sportFail = sportError;
  final c = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      activeTeamIdProvider.overrideWith(Group.new),
      // Screen scenarios use a fixed QA date, independent of midnight timers.
      historyDateProvider.overrideWithValue(DateTime(2026, 12, 22)),
      activeTeamProvider.overrideWith(Team.new),
      allSessionsProvider.overrideWith((ref) {
        final group = ref.watch(activeTeamIdProvider);
        if (l.sportFail) throw StateError('SECRET');
        return gate?.future ??
            Future.value(group == 'g' ? (data ?? samples) : [item('other')]);
      }),
      financeRepositoryProvider.overrideWithValue(l),
      if (shared != null) sharedServiceProvider.overrideWithValue(shared),
      canWriteProvider('sport').overrideWithValue(write),
      canWriteProvider('finance').overrideWithValue(write),
    ],
  );
  addTearDown(c.dispose);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const SessionsScreen()),
      GoRoute(
        path: '/seances/nouvelle',
        builder: (_, _) => const Scaffold(body: Text('CREATE')),
      ),
      GoRoute(
        path: '/seances/:id',
        builder: (_, s) =>
            Scaffold(body: Text('SPORT ${s.pathParameters['id']}')),
      ),
      GoRoute(
        path: '/seances/:id/finances',
        builder: (_, s) =>
            Scaffold(body: Text('FINANCE ${s.pathParameters['id']}')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: RepaintBoundary(
            key: const ValueKey('sport_capture'),
            child: child,
          ),
        ),
      ),
    ),
  );
  await frames(tester);
  return Harness(c, router, l);
}

Future<void> reveal(
  WidgetTester tester,
  Finder target, {
  bool horizontal = false,
}) async {
  final scroll = find
      .descendant(
        of: find.byKey(Key(horizontal ? 'history_filters' : 'history_list')),
        matching: find.byType(Scrollable),
      )
      .first;
  for (var i = 0; i < 50; i++) {
    if (target.hitTestable().evaluate().isNotEmpty) {
      if (horizontal) {
        await Scrollable.ensureVisible(tester.element(target));
        await frames(tester);
      }
      return;
    }
    await tester.drag(
      scroll,
      horizontal ? const Offset(-220, 0) : const Offset(0, -160),
    );
    await frames(tester);
  }
  fail('Unreachable $target');
}

void verifyParagraphs(WidgetTester tester) {
  for (final element in find.byType(RichText).evaluate()) {
    final paragraph = element.renderObject;
    if (paragraph is! RenderParagraph) continue;
    expect(
      paragraph.didExceedMaxLines,
      isFalse,
      reason: paragraph.text.toPlainText(),
    );
    final text = paragraph.text.toPlainText();
    for (final box in paragraph.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: text.length),
    )) {
      expect(
        box.bottom,
        lessThanOrEqualTo(paragraph.size.height + .1),
        reason: 'Clipped glyph: $text',
      );
    }
    for (final match in RegExp(r'\S+').allMatches(text)) {
      final painter = TextPainter(
        text: TextSpan(text: match.group(0), style: paragraph.text.style),
        textDirection: TextDirection.ltr,
        textScaler: paragraph.textScaler,
      )..layout();
      if (painter.width <= paragraph.size.width) {
        final boxes = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: match.start, extentOffset: match.end),
        );
        expect(
          boxes.length,
          lessThanOrEqualTo(1),
          reason: 'Word split: ${match.group(0)} in $text',
        );
      }
      painter.dispose();
    }
  }
}

void main() {
  setUpAll(initializeV2Fonts);
  for (final entry in <String, List<String>>{
    'all': samples.map((s) => s.session.id).toList(),
    'live': ['live'],
    'ranked': ['live', 'paid', 'tournament', 'draft', 'future'],
    'friendly': ['missing'],
    'draft': ['live', 'draft'],
    'tournament': ['tournament'],
    'financial': ['live', 'missing', 'tournament', 'draft'],
  }.entries) {
    test('provider filter ${entry.key}', () async {
      final l = Ledger();
      final c = ProviderContainer(
        retry: (_, _) => null,
        overrides: [
          activeTeamIdProvider.overrideWith(Group.new),
          allSessionsProvider.overrideWith((_) async => samples),
          financeRepositoryProvider.overrideWithValue(l),
        ],
      );
      addTearDown(c.dispose);
      c.read(sessionsFilterProvider.notifier).selectFilter(entry.key);
      expect(
        (await c.read(sessionsListProvider.future)).map((s) => s.session.id),
        entry.value,
      );
    });
  }
  testWidgets('compact pills reveal the next filter on mobile', (t) async {
    await mount(t);
    expect(
      t.getSize(find.byKey(const Key('sessions_filter_all'))).width,
      lessThan(200),
    );
    expect(
      find.byKey(const Key('sessions_filter_live')).hitTestable(),
      findsOneWidget,
    );
  });
  testWidgets('real counters and live resume, no duplicate card', (t) async {
    await mount(t);
    expect(find.text('Toutes (6)'), findsOneWidget);
    expect(find.text('En direct (1)'), findsOneWidget);
    expect(find.byKey(const Key('history_card_live')), findsOneWidget);
    await t.tap(find.text('Reprendre au bord du terrain'));
    await frames(t);
    expect(find.text('SPORT live'), findsOneWidget);
  });
  for (final filter in [
    'live',
    'ranked',
    'tournament',
    'financial',
    'friendly',
    'draft',
  ]) {
    testWidgets('tap filter $filter and reset', (t) async {
      final h = await mount(t);
      final f = find.byKey(Key('sessions_filter_$filter'));
      await reveal(t, f, horizontal: true);
      expect(t.getSize(f).height, greaterThanOrEqualTo(48));
      await t.tap(f);
      await frames(t);
      expect(h.container.read(sessionsFilterProvider), filter);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('partial point says recorded, never paid; pending action', (
    t,
  ) async {
    await mount(t, data: [item('paid'), item('missing')]);
    expect(find.text('Point financier renseigné'), findsOneWidget);
    expect(find.textContaining('Cotisations réglées'), findsNothing);
    expect(find.text('Point financier à faire'), findsOneWidget);
    await reveal(t, find.byKey(const Key('history_finance_missing')));
    await t.tap(find.byKey(const Key('history_finance_missing')));
    await frames(t);
    expect(find.text('FINANCE missing'), findsOneWidget);
  });
  testWidgets('read-only can consult but cannot create', (t) async {
    await mount(t, data: [item('paid')], write: false);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.text('Consulter le point financier'), findsOneWidget);
    await t.tap(find.text('Consulter le point financier'));
    await frames(t);
    expect(find.text('FINANCE paid'), findsOneWidget);
  });
  testWidgets('cancelled and future statuses', (t) async {
    final l = Ledger()..points = {'paid': point(cancelled: true)};
    await mount(
      t,
      ledger: l,
      data: [
        item('paid'),
        item('future', at: DateTime(2200)),
      ],
    );
    expect(find.text('Point financier annulé'), findsOneWidget);
    expect(find.text('Point financier à venir'), findsOneWidget);
  });
  testWidgets('sport loading has unknown counts, not false zero', (t) async {
    final gate = Completer<List<SessionSummaryItem>>();
    await mount(t, gate: gate);
    expect(find.text('Toutes (—)'), findsOneWidget);
    expect(find.text('0 au total'), findsNothing);
    gate.complete([]);
    await frames(t);
    expect(find.text('Aucune séance pour le moment'), findsOneWidget);
  });
  testWidgets('finance loading does not block sports or claim pending', (
    t,
  ) async {
    final l = Ledger()..gate = Completer();
    await mount(t, ledger: l, data: [item('paid')]);
    expect(find.byKey(const Key('history_card_paid')), findsOneWidget);
    expect(find.text('Suivi financier en chargement…'), findsOneWidget);
    l.gate!.complete({'paid': point()});
    await frames(t);
    expect(find.text('Point financier renseigné'), findsOneWidget);
  });
  testWidgets('finance error safe and retry independent', (t) async {
    final l = Ledger()..fail = true;
    await mount(t, ledger: l, data: [item('paid')]);
    expect(find.byKey(const Key('history_card_paid')), findsOneWidget);
    expect(find.textContaining('SECRET'), findsNothing);
    expect(find.text('Suivi financier indisponible.'), findsOneWidget);
    l.fail = false;
    await t.tap(find.text('Réessayer le suivi financier'));
    await frames(t);
    expect(find.text('Point financier renseigné'), findsOneWidget);
  });
  testWidgets('finance upstream error retries the failed source', (t) async {
    final ledger = Ledger()..pointsFail = true;
    await mount(t, ledger: ledger, data: [item('paid')]);
    expect(find.text('Suivi financier indisponible.'), findsOneWidget);
    ledger.pointsFail = false;
    await t.tap(find.text('Réessayer le suivi financier'));
    await frames(t);
    expect(find.text('Point financier renseigné'), findsOneWidget);
  });
  testWidgets('sport error safe and actual retry', (t) async {
    final h = await mount(t, sportError: true);
    expect(find.text('Impossible de charger les séances.'), findsOneWidget);
    expect(find.textContaining('SECRET'), findsNothing);
    expect(find.text('Réessayer'), findsOneWidget);
    h.ledger.sportFail = false;
    await t.tap(find.text('Réessayer'));
    await frames(t);
    expect(find.byKey(const Key('history_card_paid')), findsOneWidget);
  });
  testWidgets('filtered empty recovers to all', (t) async {
    final h = await mount(t, data: [item('paid')]);
    h.container.read(sessionsFilterProvider.notifier).selectFilter('live');
    await frames(t);
    expect(find.text('Aucune séance en direct.'), findsOneWidget);
    await t.tap(find.text('Voir toutes les séances'));
    await frames(t);
    expect(h.container.read(sessionsFilterProvider), 'all');
    expect(find.byKey(const Key('history_card_paid')), findsOneWidget);
  });
  testWidgets('no group performs no financial reads', (t) async {
    final h = await mount(t);
    h.ledger.reads.clear();
    (h.container.read(activeTeamIdProvider.notifier) as Group).change(null);
    await frames(t);
    expect(
      find.text('Sélectionnez un groupe pour consulter les séances.'),
      findsOneWidget,
    );
    expect(h.ledger.reads, isEmpty);
    expect(find.byType(FloatingActionButton), findsNothing);
  });
  testWidgets(
    'switch group clears filter and ignores late financial response',
    (t) async {
      final l = Ledger()..gate = Completer();
      final h = await mount(t, ledger: l);
      h.container.read(sessionsFilterProvider.notifier).selectFilter('ranked');
      await frames(t);
      (h.container.read(activeTeamIdProvider.notifier) as Group).change('h');
      await frames(t);
      expect(h.container.read(sessionsFilterProvider), 'all');
      expect(find.byKey(const Key('history_card_paid')), findsNothing);
      l.gate!.complete({'paid': point()});
      await frames(t);
      expect(find.byKey(const Key('history_card_paid')), findsNothing);
      expect(find.byKey(const Key('history_card_other')), findsOneWidget);
    },
  );
  testWidgets('financial invalidation updates card and filter counter', (
    t,
  ) async {
    final h = await mount(t, data: [item('missing')]);
    expect(find.text('Point financier à faire'), findsOneWidget);
    h.ledger.points = {'missing': point()};
    h.container.invalidate(financialPointsProvider);
    await frames(t);
    expect(find.text('Point financier renseigné'), findsOneWidget);
    expect(find.text('Point financier à faire'), findsNothing);
  });

  testWidgets(
    'before opening excluded from pending, saved point remains visible',
    (t) async {
      final shared = FinanceClock()
        ..snapshot = {
          'opening': {'start_date': '2020-01-16'},
        };
      await mount(t, shared: shared, data: [item('missing'), item('paid')]);
      expect(find.text('Avant la reprise comptable'), findsOneWidget);
      expect(find.text('Point financier renseigné'), findsOneWidget);
    },
  );
  testWidgets(
    'opening boundary included, draft not falsely financially complete',
    (t) async {
      final shared = FinanceClock()
        ..snapshot = {
          'opening': {'start_date': '2020-01-15'},
        };
      await mount(t, shared: shared, data: [item('draft', draft: true)]);
      expect(find.text('Point financier à faire'), findsOneWidget);
    },
  );
  testWidgets('recorded future is recorded rather than upcoming', (t) async {
    final l = Ledger()..points = {'future': point()};
    await mount(
      t,
      ledger: l,
      data: [item('future', at: DateTime(2200))],
    );
    expect(find.text('Point financier renseigné'), findsOneWidget);
    expect(find.text('Point financier à venir'), findsNothing);
  });
  testWidgets('stale finance callback cannot open another group', (t) async {
    final h = await mount(t, data: [item('paid')]);
    final b = t.widget<TextButton>(
      find.byKey(const Key('history_finance_paid')),
    );
    (h.container.read(activeTeamIdProvider.notifier) as Group).change('h');
    b.onPressed!();
    await frames(t);
    expect(find.text('FINANCE paid'), findsNothing);
  });
  testWidgets('financial filter failure retains filter controls for recovery', (
    t,
  ) async {
    final l = Ledger()..fail = true;
    final h = await mount(t, ledger: l);
    h.container.read(sessionsFilterProvider.notifier).selectFilter('financial');
    await frames(t);
    expect(find.text('Suivi financier indisponible.'), findsOneWidget);
    l.fail = false;
    await t.tap(find.text('Réessayer le suivi financier'));
    await frames(t);
    expect(find.byKey(const Key('history_card_missing')), findsOneWidget);
    expect(find.byKey(const Key('history_card_paid')), findsNothing);
  });
  testWidgets('creation route and keyboard filter activation', (t) async {
    final h = await mount(t);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await frames(t);
    expect(t.takeException(), isNull);
    await t.tap(find.byType(FloatingActionButton));
    await frames(t);
    expect(find.text('CREATE'), findsOneWidget);
    expect(h.ledger.reads, everyElement('g'));
  });
  testWidgets('keyboard reaches and activates live filter', (t) async {
    final h = await mount(t);
    var reached = false;
    for (var i = 0; i < 30; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await frames(t);
      FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
        if (e.widget.key == const Key('sessions_filter_live')) reached = true;
        return !reached;
      });
      if (reached) break;
    }
    expect(reached, isTrue);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await frames(t);
    expect(h.container.read(sessionsFilterProvider), 'live');
  });
  for (final width in [320.0, 393.0, 1440.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final dark in [true, false]) {
        testWidgets('layout $width $scale $dark', (t) async {
          await mount(
            t,
            width: width,
            scale: scale,
            dark: dark,
            data: [
              item('live', live: true),
              item('paid'),
              item('tournament', tournament: true),
            ],
          );
          expect(t.takeException(), isNull);
          await captureSport(
            t,
            'history-${width.toInt()}-${(scale * 100).round()}-${dark ? 'dark' : 'light'}',
          );
          verifyParagraphs(t);
          await reveal(t, find.byKey(const Key('history_finance_tournament')));
          verifyParagraphs(t);
          await captureSport(
            t,
            'history-tournament-${width.toInt()}-${(scale * 100).round()}-${dark ? 'dark' : 'light'}',
          );
          for (final p in find.byType(RichText).evaluate()) {
            final rp = p.renderObject;
            if (rp is RenderParagraph) {
              expect(
                rp.didExceedMaxLines,
                isFalse,
                reason: rp.text.toPlainText(),
              );
            }
          }
          await reveal(
            t,
            find.byKey(const Key('sessions_filter_financial')),
            horizontal: true,
          );
          expect(
            t
                .getSize(find.byKey(const Key('sessions_filter_financial')))
                .height,
            greaterThanOrEqualTo(48),
          );
          verifyParagraphs(t);
          await captureSport(
            t,
            'history-filters-${width.toInt()}-${(scale * 100).round()}-${dark ? 'dark' : 'light'}',
          );
          expect(t.takeException(), isNull);
        });
      }
    }
  }
}
