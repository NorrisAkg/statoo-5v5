// Keep compatibility with the pinned SDK and explicit boundary fixtures.
import 'dart:async';

// Pinned Flutter 3.47 still uses material.dart.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:statoo/core/theme/app_colors.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/players/domain/player.dart';
import 'package:statoo/features/players/domain/player_chemistry.dart';
import 'package:statoo/features/players/domain/player_detail_data.dart';
import 'package:statoo/features/players/presentation/player_detail_screen.dart';
import 'package:statoo/features/players/presentation/players_screen.dart';
import 'package:statoo/features/ranking/application/ranking_providers.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/team/application/team_provider.dart';
import 'package:statoo/features/team/domain/team_info.dart';

import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart' show initializeV2Fonts;
import 'player_progress_v2_test.dart' show game;

final date = DateTime(2026);
Player person(
  String id,
  String name, {
  bool active = true,
  String group = 'g',
  String? nick,
}) => Player(
  id: id,
  name: name,
  nickname: nick,
  teamId: group,
  isActive: active,
  createdAt: date,
  updatedAt: date,
);
final List<Player> roster = [
  person(
    'p',
    'Jean-Baptiste de La Fontaine',
    nick: 'Le grand capitaine du mercredi',
  ),
  person('q', 'Karim', nick: 'Keke'),
  person('archived', 'Alice', active: false),
  person('foreign', 'SECRET FOREIGN', group: 'other'),
];

class Fixture {
  bool rosterError = false;
  bool statsError = false;
  bool historyError = false;
  bool playerError = false;
  bool chemistryError = false;
  bool write = true;
  bool failMutation = false;
  bool removeAllowed = true;
  int reads = 0;
  int writes = 0;
  String? removed;
  Completer<List<Player>>? rosterGate;
  Completer<PlayerDetailStats>? statsGate;
  Completer<List<PlayerMatchHistoryItem>>? historyGate;
  Completer<bool>? deleteGate;
  List<Player> data = [...roster];
  List<PlayerMatchHistoryItem> history = [
    game('a', goals: 3),
    game('b', day: 2),
  ];
  PlayerDetailStats stats = const PlayerDetailStats(
    matchesPlayed: 2,
    wins: 2,
    draws: 0,
    losses: 0,
    points: 6,
    goals: 3,
    assists: 1,
    yellowCards: 0,
    redCards: 0,
    appearances: 2,
  );
  bool deletable = false;
}

class Group extends ActiveTeamIdNotifier {
  Group() : super(initialValue: 'g');
  // Test-only group steering.
  // ignore: use_setters_to_change_properties
  void change(String? v) {
    state = v;
  }
}

class Team extends TeamInfoNotifier {
  @override
  Future<TeamInfo?> build() async {
    final group = ref.watch(activeTeamIdProvider);
    return group == null
        ? null
        : TeamInfo(id: group, name: 'Statoo QA — Five du mercredi');
  }
}

final fixtureProvider = Provider<Fixture>((_) => throw UnimplementedError());

class People extends PlayersNotifier {
  @override
  Future<List<Player>> build() async {
    final group = ref.watch(activeTeamIdProvider);
    final f = ref.watch(fixtureProvider);
    f.reads++;
    if (f.rosterError) throw StateError('SECRET SQL');
    if (f.rosterGate != null) return await f.rosterGate!.future;
    return group == 'g'
        ? f.data
        : [person('other', 'Autre groupe', group: 'other')];
  }

  @override
  Future<void> togglePlayerActive({
    required String id,
    required bool isActive,
  }) async {
    final f = ref.read(fixtureProvider);
    f.writes++;
    if (f.failMutation) throw StateError('SECRET WRITE');
    f.data = f.data
        .map((p) => p.id == id ? p.copyWith(isActive: isActive) : p)
        .toList();
    state = AsyncData([...f.data]);
  }

  @override
  Future<bool> removePlayer(String id) async {
    final f = ref.read(fixtureProvider);
    f.writes++;
    f.removed = id;
    if (!f.removeAllowed) return false;
    f.data = f.data.where((p) => p.id != id).toList();
    state = AsyncData([...f.data]);
    return true;
  }
}

class Harness {
  Harness(this.c, this.router, this.f);
  final ProviderContainer c;
  final GoRouter router;
  final Fixture f;
}

Future<void> frames(WidgetTester t) async {
  for (var i = 0; i < 12; i++) {
    await t.pump(const Duration(milliseconds: 25));
  }
}

Future<Harness> mount(
  WidgetTester t, {
  Fixture? fixture,
  bool detail = false,
  double width = 393,
  double scale = 1,
  bool dark = true,
  bool noGroup = false,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(width, 852);
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  final f = fixture ?? Fixture();
  final c = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      fixtureProvider.overrideWithValue(f),
      activeTeamIdProvider.overrideWith(Group.new),
      activeTeamProvider.overrideWith(Team.new),
      playersListProvider.overrideWith(People.new),
      standingsProvider.overrideWith((ref) async => []),
      deletablePlayerIdsProvider.overrideWith(
        (ref) async => f.deletable ? {'p'} : {},
      ),
      canWriteProvider('members').overrideWith((ref) {
        ref.watch(sharedStatusProvider);
        return f.write;
      }),
      playerDetailProvider('p').overrideWith((ref) async {
        final group = ref.watch(activeTeamIdProvider);
        await ref.watch(playersListProvider.future);
        if (f.playerError) throw StateError('SECRET PLAYER');
        return group == 'g' ? f.data.firstWhere((p) => p.id == 'p') : null;
      }),
      playerStatsProvider('p').overrideWith((ref) async {
        ref.watch(activeTeamIdProvider);
        if (f.statsError) throw StateError('SECRET STATS');
        return f.statsGate == null ? f.stats : await f.statsGate!.future;
      }),
      playerMatchHistoryProvider('p').overrideWith((ref) async {
        ref.watch(activeTeamIdProvider);
        if (f.historyError) throw StateError('SECRET HISTORY');
        return f.historyGate == null ? f.history : await f.historyGate!.future;
      }),
      playerChemistryProvider('p').overrideWith((ref) async {
        if (f.chemistryError) throw StateError('SECRET CHEMISTRY');
        return PlayerChemistry.empty;
      }),
      canDeletePlayerProvider('p').overrideWith(
        (ref) async =>
            f.deleteGate == null ? f.deletable : await f.deleteGate!.future,
      ),
    ],
  );
  addTearDown(c.dispose);
  if (noGroup) (c.read(activeTeamIdProvider.notifier) as Group).change(null);
  final router = GoRouter(
    initialLocation: detail ? '/joueurs/p' : '/',
    routes: [
      GoRoute(path: '/', builder: (_, _) => const PlayersScreen()),
      GoRoute(path: '/joueurs', builder: (_, _) => const PlayersScreen()),
      GoRoute(
        path: '/joueurs/:id',
        builder: (_, s) => s.pathParameters['id'] == 'p'
            ? const PlayerDetailScreen(playerId: 'p')
            : Scaffold(body: Text('PROFILE ${s.pathParameters['id']}')),
      ),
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
  return Harness(c, router, f);
}

Future<void> reveal(
  WidgetTester t,
  Finder target, {
  bool detail = false,
}) async {
  final scroll = find
      .descendant(
        of: find.byKey(Key(detail ? 'profile_list' : 'roster_list')),
        matching: find.byType(Scrollable),
      )
      .first;
  for (var i = 0; i < 70; i++) {
    if (target.hitTestable().evaluate().isNotEmpty) {
      await Scrollable.ensureVisible(t.element(target));
      await frames(t);
      return;
    }
    await t.drag(scroll, const Offset(0, -160));
    await frames(t);
  }
  fail('Unreachable $target');
}

void paragraphs() {
  for (final e in find.byType(RichText).evaluate()) {
    final r = e.renderObject;
    if (r is! RenderParagraph) continue;
    final text = r.text.toPlainText();
    expect(r.didExceedMaxLines, isFalse, reason: text);
    for (final b in r.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: text.length),
    )) {
      expect(
        b.bottom,
        lessThanOrEqualTo(r.size.height + .1),
        reason: 'Glyph clipped $text',
      );
    }
    for (final m in RegExp(r'\S+').allMatches(text)) {
      final p = TextPainter(
        text: TextSpan(text: m.group(0), style: r.text.style),
        textDirection: TextDirection.ltr,
        textScaler: r.textScaler,
      )..layout();
      if (p.width <= r.size.width) {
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
      p.dispose();
    }
  }
}

void main() {
  setUpAll(initializeV2Fonts);
  testWidgets('segmentation group counts stable while searching and clearing', (
    t,
  ) async {
    await mount(t);
    expect(find.text('Actifs (2)'), findsOneWidget);
    expect(find.text('Archivés (1)'), findsOneWidget);
    expect(find.text('SECRET FOREIGN'), findsNothing);
    expect(find.text('Alice'), findsNothing);
    await t.enterText(find.byType(TextField), 'keke');
    await frames(t);
    expect(find.text('Karim'), findsOneWidget);
    expect(find.text('Actifs (2)'), findsOneWidget);
    await t.tap(find.byTooltip('Effacer la recherche'));
    await frames(t);
    await t.tap(find.byKey(const Key('roster_archived')));
    await frames(t);
    expect(find.text('Alice'), findsOneWidget);
    expect(find.text('Karim'), findsNothing);
    expect(
      t
          .widget<Semantics>(find.byKey(const Key('roster_archived')))
          .properties
          .selected,
      isTrue,
    );
  });
  testWidgets('empty selected segment and no result are distinct', (t) async {
    await mount(t, fixture: Fixture()..data = [person('p', 'Alice')]);
    await t.tap(find.byKey(const Key('roster_archived')));
    await frames(t);
    expect(find.text('Aucun joueur archivé'), findsOneWidget);
    await t.tap(find.byKey(const Key('roster_active')));
    await frames(t);
    await t.enterText(find.byType(TextField), 'missing');
    await frames(t);
    expect(find.textContaining('Aucun résultat'), findsOneWidget);
  });
  testWidgets('empty global and no group no reads', (t) async {
    final h = await mount(t, noGroup: true);
    expect(h.f.reads, 0);
    expect(
      find.text('Sélectionnez un groupe pour consulter l’effectif.'),
      findsOneWidget,
    );
  });
  testWidgets('roster loading counts unknown and recoverable error', (t) async {
    final f = Fixture()..rosterGate = Completer();
    final h = await mount(t, fixture: f);
    expect(find.text('Actifs (—)'), findsOneWidget);
    f.rosterGate!.completeError(StateError('SECRET LOAD'));
    await frames(t);
    expect(find.textContaining('SECRET'), findsNothing);
    expect(find.text('Impossible de charger les joueurs.'), findsOneWidget);
    f.rosterGate = null;
    await t.tap(find.text('Réessayer'));
    await frames(t);
    expect(find.text('Actifs (2)'), findsOneWidget);
    expect(h.f.reads, greaterThan(1));
  });
  testWidgets('group switch resets query and status and masks old rows', (
    t,
  ) async {
    final h = await mount(t);
    await t.tap(find.byKey(const Key('roster_archived')));
    await t.enterText(find.byType(TextField), 'alice');
    await frames(t);
    (h.c.read(activeTeamIdProvider.notifier) as Group).change('other');
    await frames(t);
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(find.text('Autre groupe'), findsOneWidget);
    expect(find.text('Alice'), findsNothing);
    expect(
      t
          .widget<Semantics>(find.byKey(const Key('roster_active')))
          .properties
          .selected,
      isTrue,
    );
  });
  testWidgets('roster read-only and explicit management action', (t) async {
    final h = await mount(t, fixture: Fixture()..write = false);
    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.byTooltip('Gérer Jean-Baptiste de La Fontaine'), findsNothing);
    h.f.write = true;
    h.c.read(sharedStatusProvider.notifier).refresh();
    await frames(t);
    expect(
      find.byTooltip('Gérer Jean-Baptiste de La Fontaine'),
      findsOneWidget,
    );
    await t.tap(find.byTooltip('Gérer Jean-Baptiste de La Fontaine'));
    await frames(t);
    expect(find.text('Modifier le joueur'), findsOneWidget);
  });
  testWidgets('keyboard can activate archived tab', (t) async {
    await mount(t);
    var reached = false;
    for (var i = 0; i < 25; i++) {
      await t.sendKeyEvent(LogicalKeyboardKey.tab);
      await frames(t);
      FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
        if (e.widget.key == const Key('roster_archived')) reached = true;
        return !reached;
      });
      if (reached) break;
    }
    expect(reached, isTrue);
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await frames(t);
    expect(find.text('Alice'), findsOneWidget);
  });
  testWidgets('profile shows real next target 2/3 and history navigation', (
    t,
  ) async {
    await mount(t, detail: true);
    await reveal(t, find.byKey(const Key('profile_next_badge')), detail: true);
    expect(find.text('Prochain badge'), findsOneWidget);
    expect(find.text('2/3'), findsOneWidget);
    expect(find.textContaining('5 victoires'), findsNothing);
    await reveal(t, find.byKey(const Key('profile_session_b')), detail: true);
    await t.tap(find.byKey(const Key('profile_session_b')));
    await frames(t);
    expect(find.text('SESSION b'), findsOneWidget);
  });
  testWidgets('history loading no fake badge or delete eligibility', (t) async {
    final f = Fixture()
      ..historyGate = Completer()
      ..deleteGate = Completer();
    await mount(t, fixture: f, detail: true);
    expect(find.byTooltip('Supprimer le joueur'), findsNothing);
    await reveal(t, find.text('Historique en chargement…'), detail: true);
    expect(find.byKey(const Key('profile_next_badge')), findsNothing);
    f.historyGate!.complete(f.history);
    f.deleteGate!.complete(false);
    await frames(t);
    await reveal(t, find.byKey(const Key('profile_next_badge')), detail: true);
    expect(find.text('2/3'), findsOneWidget);
  });
  for (final source in ['stats', 'history', 'player', 'chemistry']) {
    testWidgets('profile $source error safe and retry', (t) async {
      final f = Fixture();
      if (source == 'stats') f.statsError = true;
      if (source == 'history') f.historyError = true;
      if (source == 'player') f.playerError = true;
      if (source == 'chemistry') f.chemistryError = true;
      await mount(t, fixture: f, detail: true);
      final label = switch (source) {
        'stats' => 'Réessayer les statistiques',
        'history' => 'Réessayer l’historique',
        'chemistry' => 'Réessayer les affinités',
        _ => 'Réessayer',
      };
      if (source != 'player') await reveal(t, find.text(label), detail: true);
      expect(find.textContaining('SECRET'), findsNothing);
      f
        ..statsError = false
        ..historyError = false
        ..playerError = false
        ..chemistryError = false;
      await t.tap(find.text(label));
      await frames(t);
      expect(find.text(label), findsNothing);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets('stats loading never substitutes a zero synthesis', (t) async {
    final f = Fixture()..statsGate = Completer();
    await mount(t, fixture: f, detail: true);
    expect(find.text('Statistiques en chargement…'), findsOneWidget);
    expect(find.byKey(const Key('profile_synthesis')), findsNothing);
    f.statsGate!.complete(f.stats);
    await frames(t);
    expect(find.byKey(const Key('profile_synthesis')), findsOneWidget);
  });
  testWidgets('empty ranked denominator has no false rate or ratio', (t) async {
    await mount(
      t,
      fixture: Fixture()
        ..stats = const PlayerDetailStats.empty()
        ..history = [],
      detail: true,
    );
    expect(find.text('—'), findsWidgets);
    await reveal(t, find.byKey(const Key('profile_next_badge')), detail: true);
    expect(find.text('0/5'), findsOneWidget);
  });
  testWidgets('foreign history never contributes or leaks', (t) async {
    await mount(
      t,
      fixture: Fixture()
        ..history = [game('foreign', player: 'foreign', goals: 99)],
      detail: true,
    );
    await reveal(t, find.byKey(const Key('profile_next_badge')), detail: true);
    expect(find.text('0/5'), findsOneWidget);
    expect(find.text('99'), findsNothing);
  });
  testWidgets('stale archive dialog cannot mutate another group', (t) async {
    final h = await mount(t, detail: true);
    await reveal(t, find.byKey(const Key('profile_archive')), detail: true);
    await t.tap(find.byKey(const Key('profile_archive')));
    await frames(t);
    final callback = t
        .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Archiver'))
        .onPressed!;
    (h.c.read(activeTeamIdProvider.notifier) as Group).change('other');
    callback();
    await frames(t);
    expect(h.f.writes, 0);
    expect(find.text('Jean-Baptiste de La Fontaine'), findsNothing);
    expect(t.takeException(), isNull);
  });
  testWidgets('revoked role prevents old profile archive callback', (t) async {
    final h = await mount(t, detail: true);
    await reveal(t, find.byKey(const Key('profile_archive')), detail: true);
    await t.tap(find.byKey(const Key('profile_archive')));
    await frames(t);
    final callback = t
        .widget<ElevatedButton>(find.widgetWithText(ElevatedButton, 'Archiver'))
        .onPressed!;
    h.f.write = false;
    h.c.read(sharedStatusProvider.notifier).refresh();
    callback();
    await frames(t);
    expect(h.f.writes, 0);
  });
  testWidgets('archive mutation failure visible and identity retained', (
    t,
  ) async {
    final h = await mount(
      t,
      fixture: Fixture()..failMutation = true,
      detail: true,
    );
    await reveal(t, find.byKey(const Key('profile_archive')), detail: true);
    await t.tap(find.byKey(const Key('profile_archive')));
    await frames(t);
    await t.tap(find.widgetWithText(ElevatedButton, 'Archiver'));
    await frames(t);
    expect(h.f.writes, 1);
    expect(
      find.text('Impossible de modifier ce joueur. Réessayez.'),
      findsOneWidget,
    );
    expect(t.takeException(), isNull);
  });
  testWidgets('roster old management sheet cannot act after group change', (
    t,
  ) async {
    final h = await mount(t);
    await t.tap(find.byTooltip('Gérer Jean-Baptiste de La Fontaine'));
    await frames(t);
    (h.c.read(activeTeamIdProvider.notifier) as Group).change('other');
    await frames(t);
    expect(find.text('Modifier le joueur'), findsNothing);
    expect(h.f.writes, 0);
  });
  testWidgets('successful archive keeps history and statistics', (t) async {
    final h = await mount(t, detail: true);
    await reveal(t, find.byKey(const Key('profile_archive')), detail: true);
    await t.tap(find.byKey(const Key('profile_archive')));
    await frames(t);
    await t.tap(find.widgetWithText(ElevatedButton, 'Archiver'));
    await frames(t);
    expect(h.f.writes, 1);
    expect(h.f.data.firstWhere((p) => p.id == 'p').isActive, isFalse);
    expect(h.f.history.length, 2);
    expect(h.f.stats.points, 6);
  });
  testWidgets('cancel archive never mutates', (t) async {
    final h = await mount(t, detail: true);
    await reveal(t, find.byKey(const Key('profile_archive')), detail: true);
    await t.tap(find.byKey(const Key('profile_archive')));
    await frames(t);
    await t.tap(find.text('Annuler'));
    await frames(t);
    expect(h.f.writes, 0);
  });
  testWidgets('delete requires explicit confirmation and repository approval', (
    t,
  ) async {
    final f = Fixture()
      ..deletable = true
      ..history = []
      ..stats = const PlayerDetailStats.empty()
      ..removeAllowed = false;
    final h = await mount(t, fixture: f, detail: true);
    await reveal(t, find.byKey(const Key('profile_delete')), detail: true);
    await t.tap(find.byKey(const Key('profile_delete')));
    await frames(t);
    expect(f.writes, 0);
    await t.tap(find.widgetWithText(ElevatedButton, 'Supprimer'));
    await frames(t);
    expect(f.writes, 1);
    expect(f.data.any((p) => p.id == 'p'), isTrue);
    expect(find.text('Impossible de supprimer ce joueur.'), findsOneWidget);
    expect(h.f.removed, 'p');
  });
  testWidgets('late roster response cannot expose previous group', (t) async {
    final f = Fixture()..rosterGate = Completer();
    final h = await mount(t, fixture: f);
    (h.c.read(activeTeamIdProvider.notifier) as Group).change('other');
    await frames(t);
    f.rosterGate!.complete(roster);
    await frames(t);
    expect(find.text('Jean-Baptiste de La Fontaine'), findsNothing);
  });
  for (final detail in [false, true]) {
    testWidgets(
      'destructive confirmation keeps danger semantics profile=$detail',
      (t) async {
        await mount(
          t,
          detail: detail,
          fixture: Fixture()
            ..deletable = true
            ..history = []
            ..stats = const PlayerDetailStats.empty(),
        );
        if (detail) {
          await reveal(
            t,
            find.byKey(const Key('profile_delete')),
            detail: true,
          );
          await t.tap(find.byKey(const Key('profile_delete')));
        } else {
          await t.tap(find.byTooltip('Supprimer ce joueur'));
        }
        await frames(t);
        final f = find.widgetWithText(ElevatedButton, 'Supprimer');
        await captureSport(t, 'deletion-${detail ? 'profile' : 'roster'}');
        expect(
          t.widget<ElevatedButton>(f).style?.backgroundColor?.resolve({}),
          t.element(f).colors.danger,
        );
        await t.tap(find.text('Annuler'));
        await frames(t);
        if (detail) {
          final key = find.byKey(const Key('profile_delete'));
          expect(
            t.widget<OutlinedButton>(key).style?.foregroundColor?.resolve({}),
            t.element(key).colors.danger,
          );
        }
      },
    );
  }
  for (final width in [320.0, 393.0, 1440.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final dark in [true, false]) {
        for (final detail in [false, true]) {
          testWidgets('layout $width $scale $dark detail=$detail', (t) async {
            await mount(
              t,
              detail: detail,
              fixture: scale == 2 && detail
                  ? (Fixture()
                      ..stats = const PlayerDetailStats(
                        matchesPlayed: 12345,
                        wins: 12345,
                        draws: 0,
                        losses: 0,
                        points: 123456789,
                        goals: 123456789,
                        assists: 123456789,
                        yellowCards: 12,
                        redCards: 1,
                        appearances: 12345,
                      ))
                  : null,
              width: width,
              scale: scale,
              dark: dark,
            );
            paragraphs();
            expect(t.takeException(), isNull);
            await captureSport(
              t,
              '${detail ? 'profile' : 'roster'}-${width.toInt()}-${(scale * 100).round()}-${dark ? 'dark' : 'light'}',
            );
            if (detail) {
              await reveal(
                t,
                find.byKey(const Key('profile_next_badge')),
                detail: true,
              );
              paragraphs();
              await captureSport(
                t,
                'profile-progress-${width.toInt()}-${(scale * 100).round()}-${dark ? 'dark' : 'light'}',
              );
              await reveal(
                t,
                find.byKey(const Key('profile_session_b')),
                detail: true,
              );
            } else {
              for (final key in ['roster_active', 'roster_archived']) {
                expect(
                  t.getSize(find.byKey(Key(key))).height,
                  greaterThanOrEqualTo(48),
                );
              }
              await t.tap(find.byKey(const Key('roster_archived')));
              await frames(t);
            }
            paragraphs();
            expect(t.takeException(), isNull);
            await captureSport(
              t,
              '${detail ? 'profile-history' : 'roster-archived'}-${width.toInt()}-${(scale * 100).round()}-${dark ? 'dark' : 'light'}',
            );
          });
        }
      }
    }
  }
}
