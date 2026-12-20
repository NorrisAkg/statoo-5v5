import 'dart:async';

// Compatible with the pinned Flutter 3.47 SDK.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/stats/application/stats_providers.dart';
import 'package:statoo/features/stats/data/group_stats_repository.dart';
import 'package:statoo/features/stats/domain/group_stats.dart';
import 'package:statoo/features/stats/domain/group_totals.dart';
import 'package:statoo/features/stats/presentation/stats_screen.dart';
import 'package:statoo/features/team/application/team_provider.dart';

import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart' show initializeV2Fonts;
import 'group_stats_v2_domain_test.dart' show p, s;

GroupStats sample({
  bool warning = false,
  bool tournamentOnly = false,
  bool big = false,
}) => GroupStats.calculate(
  sessions: [
    if (!tournamentOnly) s('a', a: big ? 123456789 : 3, offset: -1),
    s(
      'b',
      a: tournamentOnly ? null : 2,
      b: tournamentOnly ? null : 1,
      tournament: tournamentOnly,
    ),
  ],
  participations: [
    if (!tournamentOnly) ...[
      p(
        'lucas',
        'a',
        name: 'Jean-Baptiste de La Fontaine',
        goals: big ? 123456788 : 2,
        assists: 1,
      ),
      p('karim', 'a', goals: 1),
      p('alice', 'a', team: 'B', goals: 1),
    ],
    p(
      'lucas',
      'b',
      name: 'Jean-Baptiste de La Fontaine',
      goals: warning ? 0 : 1,
      assists: 1,
    ),
    p('alice', 'b', goals: 1),
    p('karim', 'b', team: 'B', goals: 1),
  ],
  activePlayers: 14,
  totalPlayers: 16,
);

class Group extends ActiveTeamIdNotifier {
  Group() : super(initialValue: 'g');
  // Test-only group steering.
  // ignore: use_setters_to_change_properties
  void change(String? value) {
    state = value;
  }
}

class Source extends GroupStatsRepository {
  Source() : super(AppDatabase.instance);
  bool fail = false;
  int reads = 0;
  Completer<GroupStats>? gate;
  GroupStats value = sample();
  @override
  Future<GroupStats> getGroupStats({required String teamId}) async {
    reads++;
    if (fail) throw StateError('SECRET SQL');
    if (gate != null) return await gate!.future;
    return teamId == 'g' ? value : GroupStats.empty();
  }
}

Future<void> frames(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 25));
  }
}

class Harness {
  Harness(this.c, this.router, this.source);
  final ProviderContainer c;
  final GoRouter router;
  final Source source;
}

Future<Harness> mount(
  WidgetTester t, {
  Source? source,
  double width = 393,
  double scale = 1,
  bool dark = true,
  String? group = 'g',
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(width, 852);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final src = source ?? Source();
  final c = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      activeTeamIdProvider.overrideWith(Group.new),
      groupStatsRepositoryProvider.overrideWithValue(src),
      groupTotalsProvider.overrideWith(
        (ref) async => const GroupTotals.empty(),
      ),
    ],
  );
  addTearDown(c.dispose);
  if (group == null) {
    (c.read(activeTeamIdProvider.notifier) as Group).change(null);
  }
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, _) => const StatsScreen()),
      GoRoute(
        path: '/seances/:id',
        builder: (_, s) =>
            Scaffold(body: Text('SESSION ${s.pathParameters['id']}')),
      ),
    ],
  );
  addTearDown(router.dispose);
  await t.pumpWidget(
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
  await frames(t);
  return Harness(c, router, src);
}

Future<void> reveal(WidgetTester t, Finder target) async {
  final scroll = find
      .descendant(
        of: find.byKey(const Key('stats_list')),
        matching: find.byType(Scrollable),
      )
      .first;
  for (var i = 0; i < 80; i++) {
    if (target.hitTestable().evaluate().isNotEmpty) {
      await Scrollable.ensureVisible(t.element(target));
      await frames(t);
      return;
    }
    await t.drag(scroll, const Offset(0, -180));
    await frames(t);
  }
  fail('Unreachable $target');
}

void paragraphs() {
  for (final e in find.byType(RichText).evaluate()) {
    final r = e.renderObject;
    if (r is! RenderParagraph) continue;
    expect(r.didExceedMaxLines, isFalse, reason: r.text.toPlainText());
    final text = r.text.toPlainText();
    for (final box in r.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: text.length),
    )) {
      expect(
        box.bottom,
        lessThanOrEqualTo(r.size.height + .1),
        reason: 'Glyph clipped $text',
      );
    }
    for (final m in RegExp(r'\S+').allMatches(text)) {
      final painter = TextPainter(
        text: TextSpan(text: m.group(0), style: r.text.style),
        textDirection: TextDirection.ltr,
        textScaler: r.textScaler,
      )..layout();
      if (painter.width <= r.size.width) {
        expect(
          r
              .getBoxesForSelection(
                TextSelection(baseOffset: m.start, extentOffset: m.end),
              )
              .length,
          lessThanOrEqualTo(1),
          reason: 'Word broken ${m.group(0)}',
        );
      }
      painter.dispose();
    }
  }
}

void main() {
  setUpAll(initializeV2Fonts);
  testWidgets('Bento uses real mobilization not active roster and ratio', (
    t,
  ) async {
    await mount(t);
    for (final key in ['sessions', 'goals', 'assists', 'mobilized']) {
      expect(find.byKey(Key('stats_kpi_$key')), findsOneWidget);
    }
    expect(find.text('Joueurs mobilisés'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('stats_kpi_mobilized')),
        matching: find.text('3'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('14 actifs'), findsOneWidget);
    expect(find.textContaining('28,6 %'), findsOneWidget);
    expect(find.text('Records du groupe'), findsOneWidget);
  });
  testWidgets('empty explains absent data and never integrity verified', (
    t,
  ) async {
    await mount(t, source: Source()..value = GroupStats.empty());
    expect(find.text('Aucune séance clôturée'), findsOneWidget);
    expect(find.textContaining('100 %'), findsNothing);
    expect(
      find.text('Aucun record disponible pour le moment.'),
      findsOneWidget,
    );
  });
  testWidgets('loading never rendered as zero or empty', (t) async {
    final src = Source()..gate = Completer();
    await mount(t, source: src);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Aucune séance clôturée'), findsNothing);
    expect(find.text('0'), findsNothing);
    src.gate!.complete(sample());
    await frames(t);
    expect(find.text('Joueurs mobilisés'), findsOneWidget);
  });
  testWidgets('safe error and actual retry', (t) async {
    final src = Source()..fail = true;
    await mount(t, source: src);
    expect(
      find.text('Impossible de charger les statistiques.'),
      findsOneWidget,
    );
    expect(find.textContaining('SECRET'), findsNothing);
    src.fail = false;
    await t.tap(find.text('Réessayer'));
    await frames(t);
    expect(find.text('Joueurs mobilisés'), findsOneWidget);
  });
  testWidgets('null group no queries', (t) async {
    final src = Source();
    await mount(t, source: src, group: null);
    expect(src.reads, 0);
    expect(
      find.text('Sélectionnez un groupe pour consulter les statistiques.'),
      findsOneWidget,
    );
  });
  testWidgets('group switch discards late data and stale record callback', (
    t,
  ) async {
    final h = await mount(t);
    await reveal(t, find.byKey(const Key('stats_record_wildestMatch')));
    final button = t.widget<TextButton>(
      find.byKey(const Key('stats_record_wildestMatch')),
    );
    h.source.gate = Completer();
    (h.c.read(activeTeamIdProvider.notifier) as Group).change('other');
    await frames(t);
    expect(find.text('Joueurs mobilisés'), findsNothing);
    button.onPressed!();
    await frames(t);
    expect(find.text('SESSION a'), findsNothing);
    h.source.gate!.complete(GroupStats.empty());
    await frames(t);
    expect(find.textContaining('Jean-Baptiste'), findsNothing);
    expect(find.text('Aucune séance clôturée'), findsOneWidget);
  });
  testWidgets('legacy total invalidation reloads the entire snapshot', (
    t,
  ) async {
    final h = await mount(t);
    final before = h.source.reads;
    h.source.value = GroupStats.empty();
    h.c.invalidate(groupTotalsProvider);
    await frames(t);
    expect(h.source.reads, greaterThan(before));
    expect(find.text('Aucune séance clôturée'), findsOneWidget);
  });
  testWidgets('refresh awaits query and reloads records', (t) async {
    final h = await mount(t);
    h.source.gate = Completer();
    var done = false;
    final refresh = t
        .widget<RefreshIndicator>(find.byType(RefreshIndicator))
        .onRefresh()
        .then((_) {
          done = true;
        });
    await frames(t);
    expect(done, isFalse);
    h.source.gate!.complete(GroupStats.empty());
    await frames(t);
    await refresh;
    expect(done, isTrue);
    expect(find.text('Aucune séance clôturée'), findsOneWidget);
  });
  testWidgets('record navigation available to readers and target at least 48', (
    t,
  ) async {
    await mount(t);
    final f = find.byKey(const Key('stats_record_wildestMatch'));
    await reveal(t, f);
    expect(t.getSize(f).height, greaterThanOrEqualTo(48));
    await t.tap(f);
    await frames(t);
    expect(find.text('SESSION a'), findsOneWidget);
  });
  testWidgets('keyboard can focus and activate record action', (t) async {
    await mount(t);
    await reveal(t, find.byKey(const Key('stats_record_wildestMatch')));
    var reached = false;
    for (var i = 0; i < 50; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await frames(t);
      FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
        if (e.widget.key == const Key('stats_record_wildestMatch')) {
          reached = true;
        }
        return !reached;
      });
      if (reached) break;
    }
    expect(reached, isTrue);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await frames(t);
    expect(find.text('SESSION a'), findsOneWidget);
  });
  for (final warning in [false, true]) {
    testWidgets(
      'integrity ${warning ? 'warning' : 'verified'} at per-session level',
      (t) async {
        await mount(t, source: Source()..value = sample(warning: warning));
        await reveal(t, find.byKey(const Key('stats_integrity')));
        expect(
          find.textContaining(
            warning ? 'séance à vérifier' : '100 % des scores classiques',
          ),
          findsOneWidget,
        );
        await captureSport(
          t,
          'stats-integrity-${warning ? 'warning' : 'verified'}',
        );
      },
    );
  }
  testWidgets(
    'invalid-only participation does not say zero sessions to check',
    (t) async {
      await mount(
        t,
        source: Source()
          ..value = GroupStats(
            totals: GroupTotals.fromMap({'total_sessions': 1}),
            classicSessions: 1,
            invalidParticipations: 1,
          ),
      );
      await reveal(t, find.byKey(const Key('stats_integrity')));
      expect(find.text('Participations à vérifier'), findsOneWidget);
      expect(find.text('0 séance à vérifier'), findsNothing);
    },
  );
  testWidgets('tournament-only neutral independent score notice', (t) async {
    await mount(t, source: Source()..value = sample(tournamentOnly: true));
    await reveal(t, find.byKey(const Key('stats_integrity')));
    expect(find.textContaining('aucun score indépendant'), findsOneWidget);
    expect(find.textContaining('100 %'), findsNothing);
  });
  testWidgets('unknown classic goals not displayed as known total', (t) async {
    await mount(
      t,
      source: Source()
        ..value = GroupStats.calculate(
          sessions: [s('broken', a: null)],
          participations: [],
          activePlayers: 0,
          totalPlayers: 0,
        ),
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('stats_kpi_goals')),
        matching: find.text('—'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('stats_kpi_goals')),
        matching: find.textContaining('Score manquant'),
      ),
      findsOneWidget,
    );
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
            source: Source()..value = sample(big: scale == 2),
          );
          paragraphs();
          expect(t.takeException(), isNull);
          await captureSport(
            t,
            'stats-${width.toInt()}-${(scale * 100).round()}-${dark ? 'dark' : 'light'}',
          );
          await reveal(t, find.byKey(const Key('stats_records')));
          paragraphs();
          await captureSport(
            t,
            'stats-records-${width.toInt()}-${(scale * 100).round()}-${dark ? 'dark' : 'light'}',
          );
          await reveal(t, find.byKey(const Key('stats_integrity')));
          paragraphs();
          expect(t.takeException(), isNull);
          await captureSport(
            t,
            'stats-integrity-${width.toInt()}-${(scale * 100).round()}-${dark ? 'dark' : 'light'}',
          );
        });
      }
    }
  }
}
