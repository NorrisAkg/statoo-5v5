import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/shared/application/shared_providers.dart';
import 'package:statoo/features/shared/data/shared_service.dart';
import 'package:statoo/features/shared/presentation/shared_group_screen.dart';

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget buildSubject({
    required SharedService service,
    bool dark = false,
    double textScale = 1.0,
    bool setup = true,
  }) {
    return ProviderScope(
      overrides: [sharedServiceProvider.overrideWithValue(service)],
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        home: SharedGroupScreen(setup: setup),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
    );
  }

  testWidgets(
    'Rejoindre affiche un sélecteur clair 2 profils sans CheckboxListTile',
    (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final service = SharedService(AppDatabase.instance);
      addTearDown(service.dispose);

      await tester.pumpWidget(buildSubject(service: service));
      await tester.runAsync(GoogleFonts.pendingFonts);
      await tester.pumpAndSettle();

      // Pas d'ancienne case à cocher
      expect(find.byType(CheckboxListTile), findsNothing);

      // Sélecteur 2 profils
      expect(find.text('Gestionnaire / Admin'), findsOneWidget);
      expect(find.text('Accès membre (lecture seule)'), findsOneWidget);

      // Mode par défaut : Gestionnaire / Admin
      expect(find.text('Identifiant du groupe'), findsOneWidget);
      expect(find.text('Identifiant'), findsOneWidget);
      expect(find.text('Mot de passe'), findsOneWidget);
      expect(find.text('Mot de passe oublié ?'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Se connecter'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Se connecter'), findsOneWidget);
      expect(find.text("Code d'invitation"), findsNothing);
    },
  );

  testWidgets(
    'Basculer vers Accès membre (lecture seule) adapte champs, aide et bouton, et nettoie les erreurs',
    (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final service = SharedService(AppDatabase.instance);
      addTearDown(service.dispose);

      await tester.pumpWidget(buildSubject(service: service));
      await tester.runAsync(GoogleFonts.pendingFonts);
      await tester.pumpAndSettle();

      // Basculer vers Accès membre (lecture seule)
      await tester.tap(find.text('Accès membre (lecture seule)'));
      await tester.pumpAndSettle();

      expect(find.text('Identifiant du groupe'), findsOneWidget);
      expect(find.text("Code d'invitation"), findsOneWidget);
      expect(find.textContaining('Aucun mot de passe requis'), findsOneWidget);
      expect(find.text('Identifiant'), findsNothing);
      expect(find.text('Mot de passe'), findsNothing);
      expect(find.text('Mot de passe oublié ?'), findsNothing);

      // Soumettre à vide déclenche l'erreur code d'invitation
      await tester.scrollUntilVisible(
        find.text('Rejoindre en lecture seule'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Rejoindre en lecture seule'), findsOneWidget);
      await tester.tap(find.text('Rejoindre en lecture seule'));
      await tester.pumpAndSettle();
      expect(
        find.text("Veuillez renseigner le code d'invitation"),
        findsOneWidget,
      );

      // Revenir vers Gestionnaire / Admin efface l'erreur et restaure le formulaire
      await tester.scrollUntilVisible(
        find.text('Gestionnaire / Admin'),
        -200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Gestionnaire / Admin'));
      await tester.pumpAndSettle();

      expect(
        find.text("Veuillez renseigner le code d'invitation"),
        findsNothing,
      );
      expect(find.text('Identifiant'), findsOneWidget);
      expect(find.text('Mot de passe'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Se connecter'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Se connecter'), findsOneWidget);
    },
  );

  for (final width in [320.0, 393.0]) {
    for (final scale in [1.0, 2.0]) {
      for (final dark in [false, true]) {
        testWidgets(
          'Sélecteur 2 profils sans débordement width=$width scale=$scale dark=$dark',
          (tester) async {
            tester.view.physicalSize = Size(width, 852);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.reset);

            final service = SharedService(AppDatabase.instance);
            addTearDown(service.dispose);

            await tester.pumpWidget(
              buildSubject(service: service, dark: dark, textScale: scale),
            );
            await tester.runAsync(GoogleFonts.pendingFonts);
            await tester.pumpAndSettle();

            expect(tester.takeException(), isNull);
            expect(find.text('Gestionnaire / Admin'), findsOneWidget);
            expect(find.text('Accès membre (lecture seule)'), findsOneWidget);
          },
        );
      }
    }
  }
}
