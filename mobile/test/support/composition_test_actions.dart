import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> drawComposition(WidgetTester tester) async {
  final draw = find.byKey(const ValueKey('composition-draw'));
  await Scrollable.ensureVisible(tester.element(draw), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(draw);
  await tester.pumpAndSettle();
  final confirm = find.widgetWithText(FilledButton, 'Relancer');
  if (confirm.evaluate().isNotEmpty) {
    await tester.tap(confirm);
    await tester.pumpAndSettle();
  }
}
