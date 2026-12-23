import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/core/widgets/primary_button.dart';
import 'package:statoo/features/players/application/players_provider.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/team/application/team_provider.dart';
import 'package:statoo/features/team/domain/team_info.dart';
import 'package:statoo/features/team/presentation/add_team_players_screen.dart';

import '../../support/v2_layout_fixtures.dart';
import '../players/support/player_entry_fixture.dart';

class QAGroup extends ActiveTeamIdNotifier {
  QAGroup() : super(initialValue: 'a');
  void change() => state = 'b';
}

class QATeam extends TeamInfoNotifier {
  @override
  Future<TeamInfo?> build() async => TeamInfo(
    id: ref.watch(activeTeamIdProvider) ?? 'none',
    name: 'Statoo QA',
  );
}

class Permission extends Notifier<bool> {
  @override
  bool build() => true;
  void deny() => state = false;
}

final permission = NotifierProvider<Permission, bool>(Permission.new);

class Harness {
  final repo = EntryRepository();
  final service = EntryService();
  late ProviderContainer c;
  late GoRouter router;
  Future<void> mount(
    WidgetTester t, {
    double width = 393,
    double scale = 1,
    bool dark = false,
  }) async {
    t.view.physicalSize = Size(width, 1000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    c = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        activeTeamIdProvider.overrideWith(QAGroup.new),
        teamInfoProvider.overrideWith(QATeam.new),
        playersRepositoryProvider.overrideWithValue(repo),
        sharedServiceProvider.overrideWithValue(service),
        canWriteProvider('members').overrideWith((r) => r.watch(permission)),
      ],
    );
    addTearDown(c.dispose);
    addTearDown(service.dispose);
    router = GoRouter(
      initialLocation: '/add',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: Text('Accueil QA')),
        ),
        GoRoute(path: '/add', builder: (_, _) => const AddTeamPlayersScreen()),
        GoRoute(
          path: '/other',
          builder: (_, _) => const Scaffold(body: Text('Autre page')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp.router(
          theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          routerConfig: router,
        ),
      ),
    );
    await t.pumpAndSettle();
  }
}

Finder get fields => find.byType(TextFormField);
Finder get add => find.widgetWithText(ElevatedButton, 'Ajouter ce joueur');
Future<void> enter(WidgetTester t) async {
  await t.ensureVisible(fields.first);
  await t.enterText(fields.first, ' NoraQA ');
  await t.enterText(fields.last, ' Nora ');
}

Future<void> submit(WidgetTester t, {bool settle = true}) async {
  await t.ensureVisible(add);
  await t.tap(add);
  if (settle) {
    await t.pumpAndSettle();
  } else {
    await t.pump();
  }
}

void main() {
  setUpAll(initializeV2Fonts);
  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final dark in [false, true]) {
        testWidgets('RF_FINISH welcome remains contained $width/$scale/$dark', (
          t,
        ) async {
          final h = Harness();
          await h.mount(t, width: width, scale: scale, dark: dark);
          final finish = find.widgetWithText(
            PrimaryButton,
            "Terminer et aller à l'Accueil",
          );
          await Scrollable.ensureVisible(t.element(finish), alignment: .5);
          await t.pumpAndSettle();
          await t.tap(finish);
          await t.pumpAndSettle();
          expect(find.text('Accueil QA'), findsOneWidget);
          expect(
            find.text('Bienvenue sur Statoo ! Votre effectif est prêt.'),
            findsOneWidget,
          );
          expect(t.takeException(), isNull);
        });
      }
    }
  }
  testWidgets('RF_SERIAL trims resets and focuses name after success', (
    t,
  ) async {
    final h = Harness();
    await h.mount(t);
    await enter(t);
    await submit(t);
    expect(h.repo.created.single.name, 'NoraQA');
    expect(h.repo.created.single.nickname, 'Nora');
    expect(t.widget<TextFormField>(fields.first).controller!.text, isEmpty);
    expect(t.widget<TextFormField>(fields.last).controller!.text, isEmpty);
    expect(
      t
          .widget<EditableText>(
            find.descendant(
              of: fields.first,
              matching: find.byType(EditableText),
            ),
          )
          .focusNode
          .hasFocus,
      isTrue,
    );
  });
  testWidgets(
    'RF_SERIAL locks input and single callback during delayed write',
    (t) async {
      final h = Harness();
      h.repo.createGate = Completer<void>();
      await h.mount(t);
      await enter(t);
      final callback = t.widget<ElevatedButton>(add).onPressed!;
      callback();
      callback();
      await t.pump(const Duration(milliseconds: 100));
      expect(h.repo.created, hasLength(1));
      for (final e in t.widgetList<TextFormField>(fields)) {
        expect(e.enabled, isFalse);
      }
      expect(t.widget<ElevatedButton>(add).onPressed, isNull);
      final finish = find.widgetWithText(
        PrimaryButton,
        "Terminer et aller à l'Accueil",
      );
      expect(t.widget<PrimaryButton>(finish).onPressed, isNull);
      h.repo.createGate!.complete();
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    },
  );
  testWidgets('RF_SERIAL duplicate is explicit and does not create', (t) async {
    final h = Harness();
    h.repo.players.add(entryPlayer('existing', 'a', 'NoraQA'));
    await h.mount(t);
    await enter(t);
    await submit(t);
    expect(h.repo.created, isEmpty);
    expect(
      find.text(
        'Un joueur nommé « NoraQA » existe déjà. Modifiez légèrement le nom.',
      ),
      findsOneWidget,
    );
    expect(t.widget<TextFormField>(fields.first).controller!.text, ' NoraQA ');
    expect(t.takeException(), isNull);
  });
  for (final error in ['lookup', 'write']) {
    testWidgets(
      'RF_SERIAL $error error retains input hides technical details and retries',
      (t) async {
        final h = Harness();
        h.repo.failCheck = error == 'lookup';
        h.repo.failCreate = error == 'write';
        await h.mount(t);
        await enter(t);
        await submit(t);
        expect(find.text('Ajout impossible. Réessayez.'), findsOneWidget);
        expect(find.textContaining('PRIVATE'), findsNothing);
        expect(
          t.widget<TextFormField>(fields.first).controller!.text,
          ' NoraQA ',
        );
        h.repo.failCheck = false;
        h.repo.failCreate = false;
        await submit(t);
        expect(t.widget<TextFormField>(fields.first).controller!.text, isEmpty);
        expect(t.takeException(), isNull);
      },
    );
  }
  for (final change in [
    'group',
    'permission',
    'token',
    'account',
    'page',
    'dispose',
  ]) {
    testWidgets('RF_SERIAL changed $change during lookup does not write', (
      t,
    ) async {
      final h = Harness();
      h.repo.checkGate = Completer<bool>();
      await h.mount(t);
      await enter(t);
      await submit(t, settle: false);
      if (change == 'group') {
        (h.c.read(activeTeamIdProvider.notifier) as QAGroup).change();
      } else if (change == 'permission') {
        h.c.read(permission.notifier).deny();
      } else if (change == 'token') {
        h.service.token = 'qa-renewed';
      } else if (change == 'account') {
        h.service.identity = {
          'group_id': 'a',
          'account': {
            'id': 'other',
            'roles': ['ADMIN'],
          },
        };
      } else if (change == 'page') {
        unawaited(h.router.push<void>('/other'));
      } else {
        await t.pumpWidget(const SizedBox.shrink());
      }
      await t.pump();
      h.repo.checkGate!.complete(false);
      await t.pumpAndSettle();
      expect(h.repo.created, isEmpty);
      expect(t.takeException(), isNull);
    });
  }
  for (final dispose in [false, true]) {
    testWidgets(
      'RF_SERIAL late write dispose=$dispose has no form side effects',
      (t) async {
        final h = Harness();
        h.repo.createGate = Completer<void>();
        await h.mount(t);
        await enter(t);
        await submit(t, settle: false);
        if (dispose) {
          await t.pumpWidget(const SizedBox.shrink());
        } else {
          unawaited(h.router.push<void>('/other'));
          await t.pumpAndSettle();
        }
        h.repo.createGate!.complete();
        await t.pumpAndSettle();
        expect(h.repo.created.single.group, 'a');
        expect(t.takeException(), isNull);
        if (!dispose) expect(find.text('Autre page'), findsOneWidget);
      },
    );
  }
  testWidgets('RF_SERIAL read only blocks the inline addition', (t) async {
    final h = Harness();
    await h.mount(t);
    h.c.read(permission.notifier).deny();
    await t.pumpAndSettle();
    expect(t.widget<ElevatedButton>(add).onPressed, isNull);
    expect(h.repo.created, isEmpty);
  });
}
