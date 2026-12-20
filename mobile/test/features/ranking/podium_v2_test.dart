import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/core/widgets/player_avatar.dart';
import 'package:statoo/features/ranking/application/ranking_providers.dart';
import 'package:statoo/features/ranking/data/ranking_repository.dart';
import 'package:statoo/features/ranking/domain/player_form.dart';
import 'package:statoo/features/ranking/domain/standing_entry.dart';
import 'package:statoo/features/ranking/presentation/standings_screen.dart';
import 'package:statoo/features/team/application/team_provider.dart';

import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart';

StandingEntry entry(
  int rank, {
  String? id,
  String? name,
  String? nickname,
  int? points,
  bool active = true,
  String? photo,
  int matches = 14,
}) => StandingEntry(
  rank: rank,
  playerId: id ?? 'p$rank',
  name:
      name ??
      ['Lucas', 'Yassine', 'Mehdi', 'Karim', 'Théo'][((rank - 1) % 5).abs()],
  nickname: nickname,
  isActive: active,
  matchesPlayed: matches,
  wins: 9,
  draws: 3,
  losses: 2,
  points: points ?? 30 - rank,
  goals: 7,
  assists: 4,
  avatarUrl: photo,
);
const sampleForm = PlayerFormInfo(
  recent: [
    FormOutcome.win,
    FormOutcome.loss,
    FormOutcome.draw,
    FormOutcome.win,
    FormOutcome.win,
  ],
  rankDelta: 2,
);

class RankingFake extends Fake implements RankingRepository {
  final rows = <String, List<StandingEntry>>{
    'a/all': [for (var i = 1; i <= 5; i++) entry(i)],
    'b/all': [entry(1, id: 'b1', name: 'Autre groupe')],
    'a/2026-10': [entry(1, id: 'm1', name: 'Autre mois')],
  };
  final gates = <String, Completer<List<StandingEntry>>>{};
  final failures = <String>{};
  final reads = <String>[];
  @override
  Future<List<StandingEntry>> getStandings({
    String? teamId,
    String? month,
  }) async {
    final key = '$teamId/${month ?? 'all'}';
    reads.add(key);
    if (gates[key] != null) return await gates[key]!.future;
    if (failures.contains(key)) throw StateError('SQLite secret tenant error');
    return rows[key] ?? [];
  }
}

class RankingFixture {
  final repo = RankingFake();
  final forms = <String, Map<String, PlayerFormInfo>>{
    'a': {for (var i = 1; i <= 5; i++) 'p$i': sampleForm},
    'b': {
      'b1': const PlayerFormInfo(recent: [FormOutcome.loss], rankDelta: -1),
    },
  };
  Completer<Map<String, PlayerFormInfo>>? formGate;
  final formGates = <String, Completer<Map<String, PlayerFormInfo>>>{};
  bool formError = false;
  int formReads = 0;
  late ProviderContainer scope;
  late GoRouter router;
  Future<void> mount(
    WidgetTester tester, {
    double width = 393,
    double scale = 1,
    bool dark = false,
    String? group = 'a',
    bool reduced = false,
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
        rankingRepositoryProvider.overrideWithValue(repo),
        playerFormsProvider.overrideWith((ref) async {
          final id = ref.watch(activeTeamIdProvider);
          formReads++;
          final gate = formGates[id] ?? formGate;
          if (gate != null) return await gate.future;
          if (formError) throw StateError('private form error');
          return forms[id] ?? {};
        }),
        standingsPerMatchProvider.overrideWith((ref) async => []),
        topScorersProvider.overrideWith((ref) async => []),
        topAssistsProvider.overrideWith((ref) async => []),
        topCardsProvider.overrideWith((ref) async => []),
      ],
    );
    addTearDown(scope.dispose);
    router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const StandingsScreen()),
        GoRoute(
          path: '/joueurs/:id',
          builder: (_, s) =>
              Scaffold(body: Text('Profil ${s.pathParameters['id']}')),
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
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(scale),
                disableAnimations: reduced,
              ),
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

Finder podium() => find.byKey(const Key('ranking_podium'));
Finder player(int rank) => find.byKey(Key('ranking_podium_p$rank'));
Finder inPlayer(int rank, Finder target) =>
    find.descendant(of: player(rank), matching: target);
Future<void> reveal(WidgetTester tester, Finder target) async {
  final list = find.byKey(const Key('ranking_points_list'));
  expect(
    list,
    findsOneWidget,
    reason: 'La liste du classement V2 doit être disponible',
  );
  final scroll = find
      .descendant(of: list, matching: find.byType(Scrollable))
      .first;
  final position = tester.state<ScrollableState>(scroll).position;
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
  for (var i = 0; i < 35 && target.hitTestable().evaluate().isEmpty; i++) {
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
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(initializeV2Fonts);
  late RankingFixture f;
  setUp(() => f = RankingFixture());
  for (final count in [0, 1, 2, 3, 5]) {
    testWidgets('R01 $count real positions without duplicates', (tester) async {
      f.repo.rows['a/all'] = [for (var i = 1; i <= count; i++) entry(i)];
      await f.mount(tester);
      if (count == 0) {
        expect(podium(), findsNothing);
        expect(find.text('Aucun match classé enregistré'), findsOneWidget);
        return;
      }
      expect(podium(), findsOneWidget);
      for (var i = 1; i <= count; i++) {
        final target = i <= 3 ? player(i) : find.byKey(Key('ranking_row_p$i'));
        await reveal(tester, target);
        expect(
          find.descendant(of: target, matching: find.text(entry(i).name)),
          findsOneWidget,
        );
      }
      for (var i = count + 1; i <= 3; i++) {
        expect(player(i), findsNothing);
      }
      expect(find.byKey(const Key('ranking_row_p1')), findsNothing);
      if (count >= 3) {
        final positions = [
          for (final i in [2, 1, 3]) tester.getTopLeft(player(i)).dx,
        ];
        expect(positions[0], lessThan(positions[1]));
        expect(positions[1], lessThan(positions[2]));
      }
    });
  }
  testWidgets('R02 canonical rank wins over incoming order and points', (
    tester,
  ) async {
    f.repo.rows['a/all'] = [
      entry(3, points: 999),
      entry(1, points: 30),
      entry(4, points: 9999),
      entry(2, points: 30, active: false),
    ];
    await f.mount(tester);
    expect(podium(), findsOneWidget);
    for (var i = 1; i <= 3; i++) {
      expect(player(i), findsOneWidget);
      expect(inPlayer(i, find.text('#$i')), findsOneWidget);
    }
    expect(inPlayer(2, find.text('Archivé')), findsOneWidget);
    expect(find.textContaining('9V vs 8V'), findsNothing);
  });
  testWidgets('R02 missing rank never invents bronze', (tester) async {
    f.repo.rows['a/all'] = [entry(1), entry(2), entry(4)];
    await f.mount(tester);
    expect(player(3), findsNothing);
    expect(find.byKey(const Key('ranking_podium_p4')), findsNothing);
    await reveal(tester, find.byKey(const Key('ranking_row_p4')));
  });
  testWidgets('R03 podium retains real performances and nickname', (
    tester,
  ) async {
    f.repo.rows['a/all'] = [entry(1, nickname: 'Capitaine')];
    await f.mount(tester);
    expect(player(1), findsOneWidget);
    for (final label in [
      'Lucas',
      '« Capitaine »',
      '29 pts',
      '14 matchs',
      '9V · 3N · 2D',
      '7 buts · 4 passes',
      '▲ +2',
    ]) {
      expect(inPlayer(1, find.text(label)), findsOneWidget);
    }
  });
  for (final number in [0, 999999999]) {
    testWidgets('R03 exact points and match count $number', (tester) async {
      f.repo.rows['a/all'] = [entry(1, points: number, matches: number)];
      await f.mount(tester);
      expect(inPlayer(1, find.text('$number pts')), findsOneWidget);
      expect(inPlayer(1, find.text('$number matchs')), findsOneWidget);
    });
  }
  for (var rank = 1; rank <= 5; rank++) {
    testWidgets('R04 navigate real player $rank', (tester) async {
      await f.mount(tester);
      await tap(
        tester,
        rank <= 3 ? player(rank) : find.byKey(Key('ranking_row_p$rank')),
      );
      expect(find.text('Profil p$rank'), findsOneWidget);
    });
  }
  testWidgets('R04 keyboard activates the first podium player', (tester) async {
    await f.mount(tester);
    await reveal(tester, player(1));
    var focused = false;
    for (var i = 0; i < 30 && !focused; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await frames(tester);
      final target = player(1).evaluate().first;
      FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
        if (e == target) focused = true;
        return true;
      });
    }
    expect(focused, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Profil p1'), findsOneWidget);
  });
  testWidgets('R05 error remains generic and retry reloads source', (
    tester,
  ) async {
    f.repo.failures.add('a/all');
    await f.mount(tester);
    expect(podium(), findsNothing);
    expect(find.textContaining('SQLite'), findsNothing);
    f.repo.failures.clear();
    await tester.tap(find.text('Réessayer'));
    await frames(tester);
    expect(podium(), findsOneWidget);
    expect(f.repo.reads, hasLength(2));
  });
  testWidgets('R05 cached podium hidden while loading and error', (
    tester,
  ) async {
    await f.mount(tester);
    expect(podium(), findsOneWidget);
    f.repo.gates['a/all'] = Completer<List<StandingEntry>>();
    f.scope.invalidate(standingsProvider);
    await frames(tester);
    expect(podium(), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsWidgets);
    f.repo.gates['a/all']!.completeError(StateError('refresh SQLite secret'));
    await frames(tester);
    expect(podium(), findsNothing);
    expect(find.textContaining('SQLite'), findsNothing);
  });
  testWidgets('R05 refresh updates canonical ranks', (tester) async {
    await f.mount(tester);
    f.repo.rows['a/all'] = [entry(1, id: 'fresh', name: 'Nouveau leader')];
    final indicator = tester.state<RefreshIndicatorState>(
      find.byType(RefreshIndicator).first,
    );
    await tester.runAsync(() => indicator.widget.onRefresh());
    await frames(tester);
    expect(find.text('Nouveau leader'), findsOneWidget);
    expect(player(1), findsNothing);
  });
  for (final mode in ['loading', 'error', 'empty']) {
    testWidgets('R06 form $mode never hides standings or invents form', (
      tester,
    ) async {
      if (mode == 'loading') {
        f.formGate = Completer<Map<String, PlayerFormInfo>>();
      }
      if (mode == 'error') f.formError = true;
      if (mode == 'empty') f.forms['a'] = {};
      await f.mount(tester);
      expect(podium(), findsOneWidget);
      expect(inPlayer(1, find.text('▲ +2')), findsNothing);
      if (mode == 'loading') {
        expect(find.text('Chargement de la forme…'), findsOneWidget);
      }
      if (mode == 'empty') {
        expect(find.text('Aucun historique récent'), findsOneWidget);
      }
      if (mode == 'error') {
        expect(find.text('Forme indisponible'), findsOneWidget);
        expect(find.textContaining('private'), findsNothing);
        f.formError = false;
        await tap(tester, find.byKey(const Key('ranking_form_retry')));
        expect(inPlayer(1, find.text('▲ +2')), findsOneWidget);
      }
    });
  }
  testWidgets('R06 refresh hides old form until it resolves', (tester) async {
    await f.mount(tester);
    f.formGate = Completer<Map<String, PlayerFormInfo>>();
    f.scope.invalidate(playerFormsProvider);
    await frames(tester);
    expect(inPlayer(1, find.text('▲ +2')), findsNothing);
    expect(podium(), findsOneWidget);
    f.formGate!.complete({
      'p1': const PlayerFormInfo(recent: [FormOutcome.loss], rankDelta: -1),
    });
    await frames(tester);
    expect(inPlayer(1, find.text('▼ -1')), findsOneWidget);
  });
  testWidgets('R07 group change ignores late standings and old form', (
    tester,
  ) async {
    f.repo.gates['a/all'] = Completer<List<StandingEntry>>();
    await f.mount(tester);
    f.scope.read(activeTeamIdProvider.notifier).state = 'b';
    await frames(tester);
    expect(find.text('Autre groupe'), findsOneWidget);
    expect(find.text('Lucas'), findsNothing);
    f.repo.gates['a/all']!.complete([entry(1)]);
    await frames(tester);
    expect(find.text('Autre groupe'), findsOneWidget);
    expect(find.text('Lucas'), findsNothing);
    expect(find.text('▲ +2'), findsNothing);
  });
  testWidgets('R07 late form cannot contaminate another group', (tester) async {
    f.formGates['a'] = Completer<Map<String, PlayerFormInfo>>();
    await f.mount(tester);
    f.repo.rows['b/all'] = [entry(1, name: 'Groupe B')];
    f.forms['b'] = {
      'p1': const PlayerFormInfo(recent: [FormOutcome.loss], rankDelta: -1),
    };
    f.scope.read(activeTeamIdProvider.notifier).state = 'b';
    await frames(tester);
    expect(inPlayer(1, find.text('▼ -1')), findsOneWidget);
    f.formGates['a']!.complete({
      'p1': const PlayerFormInfo(recent: [FormOutcome.win], rankDelta: 99),
    });
    await frames(tester);
    expect(find.text('▲ +99'), findsNothing);
    expect(inPlayer(1, find.text('▼ -1')), findsOneWidget);
  });
  testWidgets('R05 failed refresh settles with recoverable UI', (tester) async {
    await f.mount(tester);
    f.repo.failures.add('a/all');
    final indicator = tester.state<RefreshIndicatorState>(
      find.byType(RefreshIndicator).first,
    );
    await tester.runAsync(() => indicator.widget.onRefresh());
    await frames(tester);
    expect(podium(), findsNothing);
    expect(find.textContaining('SQLite'), findsNothing);
    expect(find.text('Réessayer'), findsOneWidget);
  });
  testWidgets('R07 month change keeps real scoped provider', (tester) async {
    f.repo.gates['a/all'] = Completer<List<StandingEntry>>();
    await f.mount(tester);
    f.scope.read(selectedRankingMonthProvider.notifier).selectMonth('2026-10');
    await frames(tester);
    expect(find.text('Autre mois'), findsOneWidget);
    f.repo.gates['a/all']!.complete([entry(1)]);
    await frames(tester);
    expect(find.text('Autre mois'), findsOneWidget);
    expect(find.text('Lucas'), findsNothing);
  });
  testWidgets('R07 no team does not query ranking repository', (tester) async {
    await f.mount(tester, group: null);
    expect(f.repo.reads, isEmpty);
    expect(podium(), findsNothing);
  });
  for (final source in [null, 'data:image/png;base64,not-an-image']) {
    testWidgets('R08 shared avatar source and fallback $source', (
      tester,
    ) async {
      f.repo.rows['a/all'] = [entry(1, photo: source)];
      await f.mount(tester);
      expect(player(1), findsOneWidget);
      final avatar = tester.widget<PlayerAvatar>(
        inPlayer(1, find.byType(PlayerAvatar)),
      );
      expect(avatar.source, source);
      expect(tester.takeException(), isNull);
      await tap(tester, player(1));
      expect(find.text('Profil p1'), findsOneWidget);
    });
  }
  testWidgets('R09 review keeps large point total whole at 320/200', (
    tester,
  ) async {
    f.repo.rows['a/all'] = [entry(1, points: 999999999)];
    await f.mount(tester, width: 320, scale: 2);
    await reveal(tester, player(1));
    final target = inPlayer(1, find.text('999999999 pts'));
    expect(target, findsOneWidget);
    final paragraph = tester.renderObject<RenderParagraph>(target);
    final painter = TextPainter(
      text: TextSpan(text: '999999999', style: paragraph.text.style),
      textDirection: TextDirection.ltr,
      textScaler: paragraph.textScaler,
    )..layout();
    expect(
      paragraph.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: 9),
      ),
      hasLength(1),
      reason: 'Nombre ${painter.width} dp, zone ${paragraph.size.width} dp',
    );
    painter.dispose();
  });
  for (final width in [320.0, 393.0, 1440.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final dark in [false, true]) {
        for (final long in [false, true]) {
          testWidgets('R09 $width/$scale/$dark/long=$long', (tester) async {
            if (long) {
              f.repo.rows['a/all'] = [
                for (var i = 1; i <= 5; i++)
                  entry(
                    i,
                    name: 'Jean-Baptiste de La Fontaine numéro $i',
                    nickname: 'Le capitaine des mercredis soir',
                    points: 999999999,
                  ),
              ];
            }
            await f.mount(
              tester,
              width: width,
              scale: scale,
              dark: dark,
              reduced: true,
            );
            expect(podium(), findsOneWidget);
            if (!long && width == 393 && scale == 1) {
              await captureSport(tester, 'podium-overview-$width-$scale-$dark');
            }
            for (var rank = 1; rank <= 3; rank++) {
              await reveal(tester, player(rank));
              expect(tester.takeException(), isNull);
              expect(
                tester.getSize(player(rank)).height,
                greaterThanOrEqualTo(48),
              );
              expect(
                find.descendant(
                  of: player(rank),
                  matching: find.byType(FittedBox),
                ),
                findsNothing,
              );
              for (final e
                  in find
                      .descendant(of: player(rank), matching: find.byType(Text))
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
                      reason: 'Mot cassé ${match.group(0)}',
                    );
                  }
                  painter.dispose();
                }
              }
              if (rank == 1 || rank == 3) {
                await captureSport(
                  tester,
                  'podium-$rank-$width-$scale-$dark-$long',
                );
              }
            }
            await reveal(tester, find.byKey(const Key('ranking_row_p5')));
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  }
}
