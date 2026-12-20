// Material retained for the pinned Flutter SDK.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// Test-only platform fault injection, no production dependency added.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:statoo/core/theme/theme_provider.dart';
import 'package:statoo/features/settings/application/home_preferences.dart';

class _Store extends InMemorySharedPreferencesStore {
  _Store({this.throwsError = false})
    : super.withData({'flutter.themeMode': ThemeMode.light.index});
  final bool throwsError;
  @override
  Future<bool> setValue(String type, String key, Object value) async {
    if (throwsError) throw StateError('storage');
    return false;
  }
}

void main() {
  for (final effects in [false, true]) {
    testWidgets(
      'V2 préférence personnelle refusée ne pollue pas le cache effects=$effects',
      (t) async {
        SharedPreferences.setMockInitialValues({});
        await SharedPreferences.getInstance();
        SharedPreferencesStorePlatform.instance = _Store();
        final c = ProviderContainer();
        addTearDown(c.dispose);
        if (effects) {
          await c.read(celebrationEffectsProvider.future);
          await expectLater(
            c.read(celebrationEffectsProvider.notifier).setVisible(false),
            throwsStateError,
          );
        } else {
          await c.read(showPlayerOfMonthProvider.future);
          await expectLater(
            c.read(showPlayerOfMonthProvider.notifier).setVisible(false),
            throwsStateError,
          );
        }
        final next = ProviderContainer();
        addTearDown(next.dispose);
        expect(
          await (effects
              ? next.read(celebrationEffectsProvider.future)
              : next.read(showPlayerOfMonthProvider.future)),
          isTrue,
        );
      },
    );
  }
  for (final throwsError in [false, true]) {
    testWidgets(
      'V2 thème échec persistance conserve le choix réel $throwsError',
      (t) async {
        SharedPreferences.setMockInitialValues({
          'themeMode': ThemeMode.light.index,
        });
        await SharedPreferences.getInstance();
        SharedPreferencesStorePlatform.instance = _Store(
          throwsError: throwsError,
        );
        final c = ProviderContainer();
        addTearDown(c.dispose);
        final sub = c.listen(themeModeProvider, (_, _) {});
        addTearDown(sub.close);
        await t.pump();
        expect(c.read(themeModeProvider), ThemeMode.light);
        await expectLater(
          c.read(themeModeProvider.notifier).setThemeMode(ThemeMode.dark),
          throwsA(anything),
        );
        expect(c.read(themeModeProvider), ThemeMode.light);
      },
    );
  }
  testWidgets('V2 thème choix utilisateur prioritaire sur chargement tardif', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({
      'themeMode': ThemeMode.light.index,
    });
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final sub = c.listen(themeModeProvider, (_, _) {});
    addTearDown(sub.close);
    await c.read(themeModeProvider.notifier).setThemeMode(ThemeMode.dark);
    await t.pump();
    expect(c.read(themeModeProvider), ThemeMode.dark);
  });
  for (final value in [-1, 99]) {
    testWidgets('V2 thème valeur inconnue $value retombe sur Système', (
      t,
    ) async {
      SharedPreferences.setMockInitialValues({'themeMode': value});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final sub = c.listen(themeModeProvider, (_, _) {});
      addTearDown(sub.close);
      await t.pump();
      expect(t.takeException(), isNull);
      expect(c.read(themeModeProvider), ThemeMode.system);
    });
  }
}
