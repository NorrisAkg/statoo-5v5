import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:statoo/core/theme/app_theme.dart';

/// Load bundled theme fonts before the first widget exists. Otherwise Flutter
/// 3.50 may deliver a system-font relayout after that test has been disposed.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final transport = HttpOverrides.current;
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  AppTheme.lightTheme;
  AppTheme.darkTheme;
  await GoogleFonts.pendingFonts();
  // Binding initialization installs a fake HTTP client. Preserve the original
  // transport for unit suites which exercise their own loopback server.
  HttpOverrides.global = transport;
  await testMain();
}
