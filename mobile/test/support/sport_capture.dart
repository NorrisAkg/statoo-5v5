import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Optional evidence from synthetic QA widgets; never accesses application data.
Future<void> captureSport(WidgetTester tester, String name) async {
  const directory = String.fromEnvironment('SPORT_CAPTURE_DIR');
  if (directory.isEmpty) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('sport_capture')),
  );
  await tester.runAsync(() async {
    final raster = await boundary.toImage();
    try {
      final bytes = await raster.toByteData(format: ui.ImageByteFormat.png);
      await Directory(directory).create(recursive: true);
      await File('$directory/$name.png')
          .writeAsBytes(bytes!.buffer.asUint8List());
    } finally {
      raster.dispose();
    }
  });
}
