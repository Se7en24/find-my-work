import 'package:flutter/material.dart';

import '../core/icons.dart';
import '../core/mode.dart';
import '../core/tokens.dart';
import '../core/typography.dart';
import 'fmw_ink_well.dart';

/// Filter chip (design system 5.2). 36 dp visual, 48 dp hit area, selection is
/// carried by check icon + thicker border + fill, never fill alone.
class FmwFilterChip extends StatelessWidget {
  const FmwFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
    this.semanticLabel,
    this.semanticHint,
  });

  final String label;
  final bool selected;

  /// Null disables the chip.
  final ValueChanged<bool>? onSelected;
  final IconData? icon;

  /// What a screen reader says instead of [label] (for example "Work type, none chosen").
  final String? semanticLabel;
  final String? semanticHint;

  @override
  Widget build(BuildContext context) {
    final m = context.fmw;
    final enabled = onSelected != null;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: semanticLabel ?? label,
      hint: semanticHint,
      excludeSemantics: true,
      onTap: enabled ? () => onSelected!(!selected) : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: FmwSizes.tapTarget, minWidth: FmwSizes.tapTarget),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: FmwInkWell(
            onTap: enabled ? () => onSelected!(!selected) : null,
            radius: FmwRadii.sm,
            builder: (context, pressed) {
              Color fill;
              Color border;
              Color fg = FmwColors.ink;
              double width;
              if (!enabled) {
                fill = FmwColors.disabledBg;
                border = FmwColors.hairline;
                fg = FmwColors.disabledFg;
                width = FmwBorders.hairline;
              } else if (selected) {
                fill = pressed ? m.selectedPressed : m.selectedFill;
                border = m.selectedBorder;
                width = FmwBorders.selected;
              } else {
                fill = pressed ? FmwColors.sagePressed : FmwColors.card;
                border = FmwColors.edge;
                width = FmwBorders.control;
              }
              return ConstrainedBox(
                constraints: const BoxConstraints(minHeight: FmwSizes.chipVisual),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: fill,
                    borderRadius: BorderRadius.circular(FmwRadii.sm),
                    border: Border.all(color: border, width: width),
                  ),
                  child: Padding(
                    // Constant outer size whether 1.5 or 2 dp border.
                    padding: EdgeInsets.symmetric(
                      horizontal: FmwSpacing.s3 + (FmwBorders.selected - width),
                      vertical: FmwSpacing.s1,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (selected && enabled) ...[
                          const Icon(FmwIcons.check, size: 16, color: FmwColors.ink),
                          const SizedBox(width: FmwSpacing.s1),
                        ] else if (icon != null) ...[
                          Icon(icon, size: 16, color: fg),
                          const SizedBox(width: FmwSpacing.s1),
                        ],
                        Flexible(
                          child: Text(label, style: FmwType.secondaryStrong.copyWith(color: fg)),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
