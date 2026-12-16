import 'package:flutter/material.dart';

/// Keeps a horizontal layout when there is enough room for scaled text.
/// Expanded children become full-width, naturally sized blocks when stacked.
class AdaptiveRow extends StatelessWidget {
  const AdaptiveRow({
    required this.children,
    this.minimumRowWidth = 360,
    super.key,
  });

  final List<Widget> children;
  final double minimumRowWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      if (constraints.maxWidth >= minimumRowWidth * scale) {
        return Row(children: children);
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final child in children)
            if (child is! Spacer)
              if (child is Flexible)
                SizedBox(width: double.infinity, child: child.child)
              else if (child is SizedBox && child.child == null)
                SizedBox(height: child.height ?? child.width)
              else
                child,
        ],
      );
    },
  );
}
