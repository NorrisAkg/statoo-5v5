import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/ranking/domain/player_form.dart';
import 'package:statoo/features/ranking/presentation/form_pills_row.dart';
import 'package:statoo/features/stats/domain/group_records.dart';
import 'package:statoo/features/stats/presentation/group_records_section.dart';

void main() {
  testWidgets('FormPillsRow et GroupRecordsSection s’affichent sans débordement à 320 dp / 200 %', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    const form = PlayerFormInfo(
      recent: [
        FormOutcome.win,
        FormOutcome.draw,
        FormOutcome.loss,
        FormOutcome.win,
        FormOutcome.win,
      ],
      rankDelta: 2,
    );

    const records = [
      FunRecord(
        kind: FunRecordKind.wildestMatch,
        title: 'Match le plus fou',
        value: '13 buts',
        subtitle: 'Score 7 – 6',
      ),
      FunRecord(
        kind: FunRecordKind.biggestWin,
        title: 'Plus grosse raclée',
        value: '8 – 1',
        subtitle: '+7 buts d’écart',
      ),
    ];

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 700),
          textScaler: TextScaler.linear(2.0),
        ),
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: const [
                  FormPillsRow(form: form),
                  SizedBox(height: 16),
                  GroupRecordsSection(records: records),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('▲ +2'), findsOneWidget);
    expect(find.text('V'), findsNWidgets(3));
    expect(find.text('N'), findsOneWidget);
    expect(find.text('D'), findsOneWidget);
    expect(find.text('Match le plus fou'), findsOneWidget);
    expect(find.text('13 buts'), findsOneWidget);
  });
}
