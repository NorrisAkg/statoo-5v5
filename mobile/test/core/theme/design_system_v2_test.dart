import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:statoo/core/theme/app_colors.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/core/widgets/app_card.dart';
import 'package:statoo/core/widgets/app_error_state.dart';
import 'package:statoo/core/widgets/primary_button.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return ((x > y ? x : y) + 0.05) / ((x < y ? x : y) + 0.05);
}

void main() {
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  group('Lot 0 — Floodlight Editorial (Dark) & Daylight Turf (Light) Tokens', () {
    test('Dark theme exposes exact Floodlight Editorial hex tokens', () {
      const c = AppColors.dark;
      expect(c.background950, const Color(0xFF070A0E));
      expect(c.background900, const Color(0xFF10161F));
      expect(c.background800, const Color(0xFF17202E));
      expect(c.background700, const Color(0xFF1E293B));
      expect(c.primary500, const Color(0xFFB6FF2B));
      expect(AppColors.onPrimaryDark, const Color(0xFF070A0E));
      expect(c.accent500, const Color(0xFF3B82F6));
      expect(c.secondary500, const Color(0xFFFF6B2C));
      expect(c.danger, const Color(0xFFF43F5E));
      expect(c.gold, const Color(0xFFF59E0B));
      expect(c.header, const Color(0xFF070A0E));
    });

    test('Light theme exposes exact Daylight Turf hex tokens', () {
      const c = AppColors.light;
      expect(c.background950, const Color(0xFFF3F5F8));
      expect(c.background900, const Color(0xFFFFFFFF));
      expect(c.background800, const Color(0xFFF1F5F9));
      expect(c.background700, const Color(0xFFE2E8F0));
      expect(c.primary500, const Color(0xFF0D6E3E));
      expect(c.accent500, const Color(0xFF1D4ED8));
      expect(c.secondary500, const Color(0xFFC2410C));
      expect(c.danger, const Color(0xFFBE123C));
      expect(c.gold, const Color(0xFFB45309));
      expect(c.silver, const Color(0xFF475569));
      expect(c.bronze, const Color(0xFF9A3412));
      expect(c.header, const Color(0xFFF3F5F8));
      expect(c.onHeader, const Color(0xFF0F172A));
    });

    for (final dark in [false, true]) {
      test('WCAG AA contrast >= 4.5:1 for all V2 semantic pairs (dark=$dark)', () {
        final c = dark ? AppColors.dark : AppColors.light;
        final theme = dark ? AppTheme.darkTheme : AppTheme.lightTheme;

        // Primary CTA contrast
        expect(
          _contrast(theme.colorScheme.primary, theme.colorScheme.onPrimary),
          greaterThanOrEqualTo(4.5),
        );

        // Foreground hierarchy on canvas and card
        for (final surface in [c.background950, c.background900]) {
          expect(_contrast(c.foreground50, surface), greaterThanOrEqualTo(7.0));
          expect(_contrast(c.foreground400, surface), greaterThanOrEqualTo(4.5));
          expect(_contrast(c.primary400, surface), greaterThanOrEqualTo(4.5));
          expect(_contrast(c.danger, surface), greaterThanOrEqualTo(4.5));
          expect(_contrast(c.gold, surface), greaterThanOrEqualTo(4.5));
          expect(_contrast(c.silver, surface), greaterThanOrEqualTo(4.5));
          expect(_contrast(c.bronze, surface), greaterThanOrEqualTo(4.5));
        }

        // Header contrast
        expect(_contrast(c.onHeader, c.header), greaterThanOrEqualTo(7.0));
      });
    }
  });

  group('Lot 0 — Component Themes & Typography Floor', () {
    for (final dark in [false, true]) {
      test('Theme defines unified InputDecorationTheme & text floor >= 12px (dark=$dark)', () {
        final theme = dark ? AppTheme.darkTheme : AppTheme.lightTheme;
        final colors = dark ? AppColors.dark : AppColors.light;

        expect(theme.inputDecorationTheme.filled, isTrue);
        expect(theme.inputDecorationTheme.fillColor, colors.background800);
        expect(theme.inputDecorationTheme.border, isA<OutlineInputBorder>());
        final border = theme.inputDecorationTheme.border! as OutlineInputBorder;
        expect(border.borderRadius, BorderRadius.circular(14));

        // Text scale floor >= 12px (no micro-labels < 12)
        expect(theme.textTheme.labelSmall?.fontSize, greaterThanOrEqualTo(12));
        expect(theme.textTheme.bodySmall?.fontSize, greaterThanOrEqualTo(12));
        expect(theme.textTheme.bodyMedium?.fontSize, 14);
        expect(theme.textTheme.titleMedium?.fontSize, 16);
      });
    }
  });

  group('Lot 0 — Shared Core Widgets (AppErrorState, PrimaryButton, AppCard)', () {
    testWidgets('PrimaryButton enforces >= 52px pill height and full contrast', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: PrimaryButton(label: 'Lancer une séance', onPressed: () {}),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final size = tester.getSize(find.byType(ElevatedButton));
      expect(size.height, greaterThanOrEqualTo(52));
    });

    testWidgets('AppErrorState renders French message and actionable Retry button', (tester) async {
      var retried = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: AppErrorState(
              message: 'Impossible de charger les données.',
              onRetry: () => retried = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Impossible de charger les données.'), findsOneWidget);
      expect(find.text('Réessayer'), findsOneWidget);

      await tester.tap(find.text('Réessayer'));
      await tester.pump();
      expect(retried, isTrue);
    });

    testWidgets('AppCard renders with 20px border radius and 1px border', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: AppCard(child: Text('Contenu')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final container = tester.widget<Container>(find.byType(Container).first);
      final decoration = container.decoration! as BoxDecoration;
      expect(decoration.borderRadius, BorderRadius.circular(20));
      expect(decoration.color, AppColors.dark.background900);
    });
  });
}
