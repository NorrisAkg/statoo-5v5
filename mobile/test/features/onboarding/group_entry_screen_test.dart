import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/onboarding/presentation/group_entry_screen.dart';

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget buildApp({
    required GoRouter router,
    bool dark = false,
    double textScale = 1.0,
  }) {
    return ProviderScope(
      child: MaterialApp.router(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    );
  }

  GoRouter buildRouter({List<String>? pushed}) {
    return GoRouter(
      initialLocation: '/bienvenue',
      routes: [
        GoRoute(
          path: '/bienvenue',
          builder: (_, _) => const GroupEntryScreen(),
        ),
        GoRoute(
          path: '/creer-equipe',
          builder: (_, state) {
            pushed?.add(state.uri.toString());
            return const Scaffold(body: Text('DEST_CREER'));
          },
        ),
        GoRoute(
          path: '/groupe-partage',
          builder: (_, state) {
            pushed?.add(state.uri.toString());
            return const Scaffold(body: Text('DEST_REJOINDRE'));
          },
        ),
      ],
    );
  }

  testWidgets(
    'Proposition 1 affiche le hero terrain, les pilules, les 2 cartes et le pied hors ligne',
    (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final router = buildRouter();
      await tester.pumpWidget(buildApp(router: router));
      await tester.runAsync(GoogleFonts.pendingFonts);
      await tester.pumpAndSettle();

      expect(find.text('Prêts pour le coup d’envoi\u00a0?'), findsOneWidget);
      expect(find.text('STATOO'), findsOneWidget);
      expect(find.byKey(const Key('group_entry_pitch_hero')), findsOneWidget);
      expect(find.text('Démarrer un groupe'), findsOneWidget);
      expect(find.textContaining('code d’invitation'), findsOneWidget);
      expect(find.text('Créer un groupe'), findsOneWidget);
      expect(find.text('Rejoindre un groupe'), findsOneWidget);

      // Cibles tactiles >= 48 dp
      final createSize = tester.getSize(
        find.ancestor(
          of: find.text('Créer un groupe'),
          matching: find.byType(ElevatedButton),
        ),
      );
      final joinSize = tester.getSize(
        find.ancestor(
          of: find.text('Rejoindre un groupe'),
          matching: find.byType(OutlinedButton),
        ),
      );
      expect(createSize.height, greaterThanOrEqualTo(48));
      expect(joinSize.height, greaterThanOrEqualTo(48));
    },
  );

  testWidgets('Actions Créer et Rejoindre naviguent vers les bonnes routes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final pushed = <String>[];
    final router = buildRouter(pushed: pushed);
    await tester.pumpWidget(buildApp(router: router));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Créer un groupe'));
    await tester.pumpAndSettle();
    expect(find.text('DEST_CREER'), findsOneWidget);
    expect(pushed.last, '/creer-equipe');

    router.pop();
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Rejoindre un groupe'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Rejoindre un groupe'));
    await tester.pumpAndSettle();
    expect(find.text('DEST_REJOINDRE'), findsOneWidget);
    expect(pushed.last, '/groupe-partage?installation=1');
  });

  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      for (final dark in [false, true]) {
        testWidgets(
          'Responsive sans débordement width=$width scale=$scale dark=$dark',
          (tester) async {
            tester.view.physicalSize = Size(width, 800);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.reset);

            final router = buildRouter();
            await tester.pumpWidget(
              buildApp(router: router, dark: dark, textScale: scale),
            );
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(
              find.text('Prêts pour le coup d’envoi\u00a0?'),
              findsOneWidget,
            );

            await tester.scrollUntilVisible(
              find.text('Rejoindre un groupe'),
              200,
              scrollable: find.byType(Scrollable).first,
            );
            expect(find.text('Rejoindre un groupe'), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
}
