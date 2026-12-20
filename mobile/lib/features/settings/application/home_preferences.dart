import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final showPlayerOfMonthProvider = AsyncNotifierProvider<HomePreferences, bool>(
  HomePreferences.new,
);

/// A personal device preference, never a group rule or sporting statistic.
class HomePreferences extends AsyncNotifier<bool> {
  String get preferenceKey => 'show_player_of_month';
  Future<void> _pending = Future<void>.value();

  @override
  Future<bool> build() async =>
      (await SharedPreferences.getInstance()).getBool(preferenceKey) ?? true;

  Future<void> setVisible(bool value) {
    final operation = _pending.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      try {
        if (!await prefs.setBool(preferenceKey, value)) {
          throw StateError('Préférence non enregistrée. Réessayez.');
        }
      } on Object {
        // SharedPreferences changes its cache even when a platform write fails.
        try {
          await prefs.reload();
        } on Object {
          /* Keep the original failure. */
        }
        rethrow;
      }
      if (ref.mounted) state = AsyncData(value);
    });
    _pending = operation.catchError((Object _) {});
    return operation;
  }
}

final celebrationEffectsProvider =
    AsyncNotifierProvider<CelebrationEffects, bool>(CelebrationEffects.new);

class CelebrationEffects extends HomePreferences {
  @override
  String get preferenceKey => 'celebration_effects';
}
