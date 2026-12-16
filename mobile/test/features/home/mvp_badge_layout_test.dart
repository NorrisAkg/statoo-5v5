import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon/remixicon.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/home/presentation/home_screen.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/ranking/application/ranking_providers.dart';
import 'package:statoo/features/ranking/domain/mvp_entry.dart';
import 'package:statoo/features/sessions/application/sessions_provider.dart';
import 'package:statoo/features/stats/application/stats_providers.dart';
import 'package:statoo/features/team/application/team_provider.dart';

import '../../support/v2_layout_fixtures.dart';

MvpEntry mvp({
  String? month = '2026-12',
  bool longName = false,
  double score = 124,
}) => MvpEntry(
  rank: 1,
  playerId: 'qa-mvp',
  name: longName ? 'Jean-Baptiste de La Fontaine' : 'Lucas',
  nickname: longName ? 'Le capitaine du mercredi' : 'Lulu',
  matchesPlayed: 14,
  totalSessions: 16,
  wins: 10,
  draws: 1,
  losses: 3,
  goals: 12,
  assists: 5,
  yellowCards: 1,
  redCards: 0,
  score: score,
  isEligible: true,
  missingMatches: 0,
  month: month,
);

void main() {
  setUpAll(initializeV2Fonts);
  Future<ProviderContainer> mount(
    WidgetTester tester, {
    double width = 320,
    double scale = 2,
    bool dark = false,
    MvpEntry? entry,
    String state = 'data',
    GoRouter? router,
  }) async {
    tester.view.physicalSize = Size(width, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final pending = Completer<MvpEntry?>();
    final container = ProviderContainer(
      overrides: [
        playersListProvider.overrideWith(V2Players.new),
        teamInfoProvider.overrideWith(V2Team.new),
        standingsProvider.overrideWith((ref) async => []),
        groupTotalsProvider.overrideWith((ref) async => totals),
        activeDraftSessionProvider.overrideWith((ref) async => null),
        allSessionsProvider.overrideWith((ref) async => []),
        playerOfTheMonthProvider.overrideWith(
          (ref) => switch (state) {
            'loading' => pending.future,
            'error' => Future.error(StateError('QA indisponible')),
            'none' => Future<MvpEntry?>.value(),
            _ => Future.value(entry ?? mvp()),
          },
        ),
      ],
    );
    addTearDown(container.dispose);
    Widget media(BuildContext context, Widget? child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: router == null
            ? MaterialApp(
                theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
                builder: media,
                home: const HomeScreen(),
              )
            : MaterialApp.router(
                theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
                builder: media,
                routerConfig: router,
              ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> reveal(WidgetTester tester, String label) async {
    await tester.scrollUntilVisible(
      find.text(label),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  void readable(WidgetTester tester, String label, double scale, double width) {
    final finder = find.text(label);
    final paragraph = tester.renderObject<RenderParagraph>(finder);
    final text = tester.widget<Text>(finder);
    expect(text.maxLines, isNull);
    expect(text.overflow, isNot(TextOverflow.ellipsis));
    expect(paragraph.textScaler.scale(12), 12 * scale);
    expect(
      find.ancestor(of: finder, matching: find.byType(FittedBox)),
      findsNothing,
    );
    final row = find.ancestor(of: finder, matching: find.byType(Row)).first;
    expect(
      find.descendant(of: row, matching: find.byIcon(Remix.vip_crown_fill)),
      findsOneWidget,
    );
    for (final word in label.split(' ')) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: paragraph.text.style),
        textScaler: paragraph.textScaler,
        textDirection: paragraph.textDirection,
      )..layout();
      expect(
        paragraph.size.width + 0.1,
        greaterThanOrEqualTo(math.min(painter.width, width - 90)),
        reason: 'Mot entier : $word',
      );
      painter.dispose();
    }
    expect(tester.getTopLeft(finder).dx, greaterThanOrEqualTo(16));
    expect(
      tester.getBottomRight(finder).dx,
      lessThanOrEqualTo(width - 16 + 0.1),
    );
  }

  for (final width in [320.0, 393.0, 1440.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final dark in [false, true]) {
        for (final month in ['2026-09', '2026-12']) {
          testWidgets('MB01 $width/$scale/dark=$dark/$month', (tester) async {
            await mount(
              tester,
              width: width,
              scale: scale,
              dark: dark,
              entry: mvp(month: month),
            );
            final label = month == '2026-09'
                ? 'MVP · Septembre 2026'
                : 'MVP · Décembre 2026';
            await reveal(tester, label);
            expect(tester.takeException(), isNull);
            readable(tester, label, scale, width);
            if (width == 393 && scale == 1) {
              final badge = find
                  .ancestor(
                    of: find.text(label),
                    matching: find.byType(Container),
                  )
                  .first;
              expect(
                tester.getSize(badge).width,
                lessThan(300),
                reason: 'MB07 badge nominal compact',
              );
            }
            await tester.pumpWidget(const SizedBox.shrink());
            await tester.pump();
          });
        }
      }
    }
  }
  for (final sample in <(String?, String)>[
    (null, 'Joueur du mois'),
    ('', 'Joueur du mois'),
    ('2026-99', 'MVP · 2026-99'),
    ('2026-05', 'MVP · Mai 2026'),
    ('123456789-09', 'MVP · Septembre 123456789'),
  ]) {
    for (final dark in [false, true]) {
      testWidgets(
        'MB02/03 mois=${sample.$1} dark=$dark nom long et grands points',
        (tester) async {
          await mount(
            tester,
            dark: dark,
            entry: mvp(month: sample.$1, longName: true, score: 123456.78),
          );
          await reveal(tester, sample.$2);
          expect(tester.takeException(), isNull);
          readable(tester, sample.$2, 2, 320);
          expect(find.text('123456.78 pts'), findsOneWidget);
          expect(find.text('Jean-Baptiste de La Fontaine'), findsOneWidget);
          expect(find.text('« Le capitaine du mercredi »'), findsOneWidget);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        },
      );
    }
  }
  for (final state in ['none', 'loading', 'error']) {
    testWidgets('MB04 état $state', (tester) async {
      await mount(tester, state: state);
      expect(tester.takeException(), isNull);
      expect(find.textContaining('MVP ·'), findsNothing);
      if (state == 'none') {
        await reveal(tester, 'Joueur du mois');
        expect(find.textContaining('En attente'), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }
  for (final state in ['data', 'none']) {
    testWidgets('MB05 navigation mode MVP état=$state', (tester) async {
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => const HomeScreen()),
          GoRoute(
            path: '/classement',
            builder: (_, _) => const Scaffold(body: Text('Classement MVP')),
          ),
        ],
      );
      addTearDown(router.dispose);
      final container = await mount(tester, state: state, router: router);
      final label = state == 'none' ? 'Joueur du mois' : 'MVP · Décembre 2026';
      await reveal(tester, label);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.text('Classement MVP'), findsOneWidget);
      expect(container.read(standingsViewModeProvider), StandingsViewMode.mvp);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'MB06 ancien chargement ignore la réponse après remplacement de scope',
    (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final previous = Completer<MvpEntry?>();
      var currentGroup = 'a';
      var scale = 1.0;
      late StateSetter redraw;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            redraw = setState;
            return ProviderScope(
              key: ValueKey(currentGroup),
              overrides: [
                playersListProvider.overrideWith(V2Players.new),
                teamInfoProvider.overrideWith(V2Team.new),
                standingsProvider.overrideWith((ref) async => []),
                groupTotalsProvider.overrideWith((ref) async => totals),
                allSessionsProvider.overrideWith((ref) async => []),
                activeDraftSessionProvider.overrideWith((ref) async => null),
                playerOfTheMonthProvider.overrideWith(
                  (ref) => currentGroup == 'a'
                      ? previous.future
                      : Future.value(mvp(month: '2026-05')),
                ),
              ],
              child: MaterialApp(
                theme: AppTheme.lightTheme,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: const HomeScreen(),
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(320, 852);
      redraw(() {
        currentGroup = 'b';
        scale = 2;
      });
      await tester.pumpAndSettle();
      await reveal(tester, 'MVP · Mai 2026');
      previous.complete(mvp());
      await tester.pumpAndSettle();
      expect(find.text('MVP · Décembre 2026'), findsNothing);
      expect(find.text('MVP · Mai 2026'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
