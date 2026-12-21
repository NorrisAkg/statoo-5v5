// Material remains compatible with the pinned SDK.
// ignore_for_file: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/core/widgets/primary_button.dart';
import 'package:statoo/features/onboarding/presentation/group_entry_screen.dart';

import '../../support/sport_capture.dart';
import '../../support/v2_layout_fixtures.dart';

Future<GoRouter> mount(
  WidgetTester t, {
  double width = 393,
  double height = 900,
  double scale = 1,
  bool dark = false,
}) async {
  t.view.physicalSize = Size(width, height);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final r = GoRouter(
    initialLocation: '/bienvenue',
    routes: [
      GoRoute(path: '/bienvenue', builder: (_, _) => const GroupEntryScreen()),
      GoRoute(
        path: '/creer-equipe',
        builder: (_, _) => const Scaffold(body: Text('Création')),
      ),
      GoRoute(
        path: '/groupe-partage',
        builder: (_, s) => Scaffold(
          body: Text(
            'Connexion installation=${s.uri.queryParameters['installation']}',
          ),
        ),
      ),
    ],
  );
  addTearDown(r.dispose);
  await t.pumpWidget(
    ProviderScope(
      child: MaterialApp.router(
        routerConfig: r,
        theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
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
  await t.pumpAndSettle();
  return r;
}

Finder get join => find.widgetWithText(OutlinedButton, 'Rejoindre un groupe');
Future<void> reveal(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
}

void whole(WidgetTester t, String text, String word) {
  final f = find.text(text);
  expect(f, findsOneWidget);
  final p = t.renderObject<RenderParagraph>(
    find.descendant(of: f, matching: find.byType(RichText)),
  );
  final start = text.indexOf(word);
  expect(
    p.getBoxesForSelection(
      TextSelection(baseOffset: start, extentOffset: start + word.length),
    ),
    hasLength(1),
  );
}

void main() {
  setUpAll(initializeV2Fonts);
  testWidgets('WV01 message local et connexion honnêtes sans délai inventé', (
    t,
  ) async {
    await mount(t);
    expect(find.text('STATOO'), findsOneWidget);
    expect(find.text('Prêts pour le coup d’envoi\u00a0?'), findsOneWidget);
    expect(
      find.text(
        'Créez votre groupe hors ligne. Connectez-vous pour rejoindre ou synchroniser un groupe partagé.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('minutes'), findsNothing);
    expect(find.textContaining('secondes'), findsNothing);
    expect(
      t.getSize(find.byKey(const Key('group_entry_pitch_hero'))).height,
      lessThanOrEqualTo(176),
    );
  });
  for (final create in [true, false]) {
    testWidgets('WV02 double action et retour create=$create', (t) async {
      final r = await mount(t);
      final f = create ? find.byType(PrimaryButton) : join;
      await reveal(t, f);
      final cb = create
          ? t.widget<PrimaryButton>(f).onPressed!
          : t.widget<OutlinedButton>(f).onPressed!;
      cb();
      cb();
      await t.pumpAndSettle();
      expect(
        find.text(create ? 'Création' : 'Connexion installation=1'),
        findsOneWidget,
      );
      r.pop();
      await t.pumpAndSettle();
      expect(find.byType(GroupEntryScreen), findsOneWidget);
      await reveal(t, f);
      await t.tap(f);
      await t.pumpAndSettle();
      expect(
        find.text(create ? 'Création' : 'Connexion installation=1'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
    });
    testWidgets(
      'WV03 ancien callback ignoré sur route suivante create=$create',
      (t) async {
        final r = await mount(t);
        final f = create ? find.byType(PrimaryButton) : join;
        await reveal(t, f);
        final cb = create
            ? t.widget<PrimaryButton>(f).onPressed!
            : t.widget<OutlinedButton>(f).onPressed!;
        cb();
        await t.pumpAndSettle();
        cb();
        await t.pumpAndSettle();
        r.pop();
        await t.pumpAndSettle();
        expect(find.byType(GroupEntryScreen), findsOneWidget);
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets('WV04 clavier focus et activation natifs', (t) async {
    await mount(t);
    await t.sendKeyEvent(LogicalKeyboardKey.tab);
    await t.pumpAndSettle();
    await t.sendKeyEvent(LogicalKeyboardKey.enter);
    await t.pumpAndSettle();
    expect(find.text('Création'), findsOneWidget);
  });
  for (final width in [320.0, 393.0, 1440.0]) {
    for (final height in [568.0, 900.0]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        for (final dark in [false, true]) {
          testWidgets('WV05 cadrage $width $height $scale $dark', (t) async {
            await mount(
              t,
              width: width,
              height: height,
              scale: scale,
              dark: dark,
            );
            whole(t, 'Prêts pour le coup d’envoi\u00a0?', 'Prêts');
            expect(
              t.getSize(find.byKey(const ValueKey('welcome-content'))).width,
              lessThanOrEqualTo(640),
            );
            final id =
                '${width.toInt()}-${height.toInt()}-$scale-${dark ? 'sombre' : 'clair'}';
            await captureSport(t, 'ouverture-$id');
            await reveal(t, find.byType(PrimaryButton));
            whole(t, 'Créer un groupe', 'groupe');
            expect(
              t.getSize(find.byType(PrimaryButton)).height,
              greaterThanOrEqualTo(48),
            );
            await reveal(t, join);
            whole(t, 'Rejoindre un groupe', 'Rejoindre');
            expect(t.getSize(join).height, greaterThanOrEqualTo(48));
            await captureSport(t, 'actions-$id');
            expect(t.takeException(), isNull);
          });
        }
      }
    }
  }
  for (final dark in [false, true]) {
    testWidgets('WV06 ponctuation finale solidaire dark=$dark', (t) async {
      await mount(t, dark: dark);
      final heading = t
          .widget<Text>(find.textContaining('Prêts pour le coup'))
          .data!;
      whole(t, heading, heading.substring(heading.indexOf('d’envoi')));
    });
  }
}
