import 'dart:async';

import 'package:flutter/material.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'theme_provider.g.dart';

@riverpod
class ThemeModeNotifier extends _$ThemeModeNotifier {
  @override
  ThemeMode build() {
    unawaited(_loadTheme());
    return ThemeMode.system;
  }

  int _revision = 0;
  Future<void> _pending = Future<void>.value();

  Future<void> _loadTheme() async {
    final revision = _revision;
    try {
      final prefs = await SharedPreferences.getInstance();
      final index = prefs.getInt('themeMode') ?? 0;
      if (!ref.mounted || revision != _revision) return;
      state = index >= 0 && index < ThemeMode.values.length
          ? ThemeMode.values[index]
          : ThemeMode.system;
    } on Object {
      // Keep System when the device preference store is unavailable.
    }
  }

  Future<void> setThemeMode(ThemeMode mode) {
    _revision++;
    final operation = _pending.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      try {
        if (!await prefs.setInt('themeMode', mode.index)) {
          throw StateError('Préférence non enregistrée. Réessayez.');
        }
      } on Object {
        try {
          await prefs.reload();
        } on Object {
          /* Preserve the original failure. */
        }
        rethrow;
      }
      if (ref.mounted) state = mode;
    });
    _pending = operation.catchError((Object _) {});
    return operation;
  }
}
