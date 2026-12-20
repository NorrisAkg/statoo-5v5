// Material is retained for the pinned Flutter 3.47 SDK.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/theme_provider.dart';
import '../../../core/widgets/app_card.dart';
import '../application/home_preferences.dart';

class PreferencesSection extends ConsumerStatefulWidget {
  const PreferencesSection({super.key});
  @override
  ConsumerState<PreferencesSection> createState() => _PreferencesSectionState();
}

class _PreferencesSectionState extends ConsumerState<PreferencesSection> {
  bool _busy = false;
  bool _failed = false;

  Future<void> _save(Future<void> Function() save) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
    });
    try {
      await save();
    } on Object {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(themeModeProvider);
    final player = ref.watch(showPlayerOfMonthProvider);
    final effects = ref.watch(celebrationEffectsProvider);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Préférences personnelles sur cet appareil'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final entry in const {
                ThemeMode.dark: 'Sombre',
                ThemeMode.light: 'Clair',
                ThemeMode.system: 'Système',
              }.entries)
                ChoiceChip(
                  label: Text(entry.value),
                  selected: theme == entry.key,
                  selectedColor: context.colors.primary500,
                  backgroundColor: context.colors.background800,
                  disabledColor: context.colors.background800,
                  checkmarkColor: Theme.of(context).colorScheme.onPrimary,
                  labelStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: theme == entry.key && !_busy
                        ? Theme.of(context).colorScheme.onPrimary
                        : context.colors.foreground50,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: _busy
                      ? null
                      : (_) => _save(
                          () => ref
                              .read(themeModeProvider.notifier)
                              .setThemeMode(entry.key),
                        ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          _PreferenceToggle(
            title: const Text('Afficher le joueur du mois sur l’accueil'),
            subtitle: const Text(
              'Le calcul et les classements restent inchangés.',
            ),
            value: player.value ?? true,
            onChanged: _busy || player.isLoading || player.hasError
                ? null
                : (value) => _save(
                    () => ref
                        .read(showPlayerOfMonthProvider.notifier)
                        .setVisible(value),
                  ),
          ),
          _PreferenceToggle(
            title: const Text('Animations et effets de célébration'),
            subtitle: const Text(
              'Pour les prochaines clôtures. La réduction des animations du système reste prioritaire.',
            ),
            value: effects.value ?? false,
            onChanged: _busy || effects.isLoading || effects.hasError
                ? null
                : (value) => _save(
                    () => ref
                        .read(celebrationEffectsProvider.notifier)
                        .setVisible(value),
                  ),
          ),
          if (player.hasError || effects.hasError) ...[
            const Text('Impossible de charger les préférences.'),
            TextButton(
              onPressed: _busy
                  ? null
                  : () {
                      ref
                        ..invalidate(showPlayerOfMonthProvider)
                        ..invalidate(celebrationEffectsProvider);
                    },
              child: const Text('Réessayer le chargement des préférences'),
            ),
          ],
          if (_busy) const LinearProgressIndicator(),
          if (_failed)
            Semantics(
              liveRegion: true,
              child: Text(
                'Impossible d’enregistrer la préférence. Réessayez.',
                style: TextStyle(color: context.colors.danger, height: 1.5),
              ),
            ),
        ],
      ),
    );
  }
}

class _PreferenceToggle extends StatelessWidget {
  const _PreferenceToggle({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    this.contentPadding = EdgeInsets.zero,
  });
  final Text title;
  final Text subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final EdgeInsetsGeometry contentPadding;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final stacked =
          constraints.maxWidth < 420 &&
          MediaQuery.textScalerOf(context).scale(14) > 18;
      if (!stacked) {
        return SwitchListTile(
          contentPadding: contentPadding,
          title: title,
          subtitle: subtitle,
          value: value,
          onChanged: onChanged,
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DefaultTextStyle.merge(
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(height: 1.5),
              child: title,
            ),
            const SizedBox(height: 4),
            DefaultTextStyle.merge(
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(height: 1.5),
              child: subtitle,
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(value ? 'Activé' : 'Désactivé'),
                const SizedBox(width: 12),
                Semantics(
                  label: title.data,
                  child: Switch(value: value, onChanged: onChanged),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
}
