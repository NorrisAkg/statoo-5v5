import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../domain/player_form.dart';

class FormPillsRow extends StatelessWidget {
  const FormPillsRow({required this.form, super.key});

  final PlayerFormInfo form;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final delta = form.rankDelta;
    final semanticSummary =
        'Forme récente : ${form.recent.map((o) => o.semanticLabel).join(', ')}';

    return Semantics(
      label: semanticSummary,
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final outcome in form.recent)
            ExcludeSemantics(
              child: Container(
                constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: _outcomeColor(colors, outcome).withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: _outcomeColor(
                      colors,
                      outcome,
                    ).withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  outcome.shortLabel,
                  style: TextStyle(
                    color: _outcomeColor(colors, outcome),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          if (delta != null && delta != 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: (delta > 0 ? colors.primary500 : colors.danger)
                    .withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                delta > 0 ? '▲ +$delta' : '▼ $delta',
                style: TextStyle(
                  color: delta > 0 ? colors.primary500 : colors.danger,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Color _outcomeColor(AppColorsExtension colors, FormOutcome outcome) =>
      switch (outcome) {
        FormOutcome.win => colors.primary500,
        FormOutcome.draw => colors.foreground400,
        FormOutcome.loss => colors.danger,
      };
}
