import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/core/widgets/initial_avatar.dart';
import 'package:statoo/core/widgets/player_avatar.dart';

import '../support/v2_layout_fixtures.dart';

void main() {
  setUpAll(initializeV2Fonts);
  for (final photoWrapper in [false, true]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 1.3, 2.0]) {
        testWidgets(
          'GT12 initiale entière wrapper=$photoWrapper dark=$dark scale=$scale',
          (tester) async {
            final avatar = photoWrapper
                ? const PlayerAvatar(
                    scaleInitialWithText: true,
                    source: null,
                    initial: 'L',
                    baseColor: Colors.green,
                    size: 48,
                  )
                : const InitialAvatar(
                    scaleWithText: true,
                    initial: 'L',
                    baseColor: Colors.green,
                    size: 42,
                  );
            await tester.pumpWidget(
              MaterialApp(
                theme: dark ? AppTheme.darkTheme : AppTheme.lightTheme,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: Scaffold(body: Center(child: avatar)),
              ),
            );
            await tester.pumpAndSettle();
            final paragraph = tester.renderObject<RenderParagraph>(
              find.text('L'),
            );
            final painter = TextPainter(
              text: paragraph.text,
              textDirection: paragraph.textDirection,
              textScaler: paragraph.textScaler,
            )..layout(maxWidth: tester.getSize(find.text('L')).width);
            final textHeight = painter.height;
            painter.dispose();
            final avatarHeight = tester.getSize(find.byWidget(avatar)).height;
            expect(
              avatarHeight,
              greaterThanOrEqualTo(textHeight),
              reason:
                  'Le contenant doit grandir, pas rogner ou réduire l’initiale',
            );
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
  const png =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4z8DwHwAFAAH/iZk9HQAAAABJRU5ErkJggg==';
  for (final valid in [false, true])
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets(
        'GT13 portrait réel stable et fallback lisible valid=$valid scale=$scale',
        (tester) async {
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.lightTheme,
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Scaffold(
                body: Center(
                  child: PlayerAvatar(
                    source: valid
                        ? 'data:image/png;base64,$png'
                        : 'data:image/png;base64,AQID',
                    initial: 'L',
                    baseColor: Colors.green,
                    size: 48,
                    scaleInitialWithText: true,
                  ),
                ),
              ),
            ),
          );
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pumpAndSettle();
          if (valid) {
            expect(
              tester.getSize(find.byType(PlayerAvatar)),
              const Size(48, 48),
            );
          } else {
            expect(find.text('L'), findsOneWidget);
            expect(
              tester.getSize(find.byType(PlayerAvatar)).height,
              48 * scale,
            );
          }
          expect(tester.takeException(), isNull);
        },
      );
    }
  testWidgets('GT13 les autres initiales gardent leur contrat de taille', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: const Center(
            child: InitialAvatar(
              initial: 'L',
              baseColor: Colors.green,
              size: 42,
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(InitialAvatar)), const Size(42, 42));
  });
}
