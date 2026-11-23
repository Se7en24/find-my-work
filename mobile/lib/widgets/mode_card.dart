import 'package:flutter/material.dart';

import '../core/icons.dart';
import '../core/mode.dart';
import '../core/tokens.dart';
import '../core/typography.dart';
import 'fmw_ink_well.dart';

/// Role card (UX 2.1.7, design system 5.10): title in title2, body in body, at
/// least 120 dp tall. The selected card takes the mode fill (lime for work,
/// blue tint for hiring), a 2 dp border and a check, so selection never rests
/// on colour alone. Shared by the sign-up role screen (extracted from the old
/// mode sheet, which is retired by D19).
class FmwModeCard extends StatelessWidget {
  const FmwModeCard({
    super.key,
    required this.title,
    required this.body,
    required this.selected,
    required this.mode,
    required this.onTap,
  });

  final String title;
  final String body;
  final bool selected;
  final AppMode mode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = FmwMode.of(mode);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: '$title, $body',
      excludeSemantics: true,
      onTap: onTap,
      child: FmwInkWell(
        onTap: onTap,
        radius: FmwRadii.md,
        overlay: FmwColors.pressOverlayOnLight,
        builder: (context, pressed) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 120),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: selected ? m.selectedFill : FmwColors.card,
              borderRadius: BorderRadius.circular(FmwRadii.md),
              border: Border.all(
                color: selected ? m.selectedBorder : FmwColors.edge,
                width: selected ? FmwBorders.selected : FmwBorders.control,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(FmwSpacing.s4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(title, style: FmwType.title2),
                        const SizedBox(height: FmwSpacing.s1),
                        Text(body, style: FmwType.body.copyWith(color: FmwColors.ink2)),
                      ],
                    ),
                  ),
                  if (selected) ...[
                    const SizedBox(width: FmwSpacing.s3),
                    const Icon(FmwIcons.check, size: FmwSizes.iconCard, color: FmwColors.ink),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
