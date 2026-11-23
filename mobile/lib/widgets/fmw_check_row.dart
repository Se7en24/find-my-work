import 'package:flutter/material.dart';

import '../core/icons.dart';
import '../core/tokens.dart';
import '../core/typography.dart';
import 'fmw_ink_well.dart';

/// A tick-box row. The whole row is the tap target (48 dp minimum). The tick
/// is a box with a check mark and a thicker border, never colour alone.
class FmwCheckRow extends StatelessWidget {
  const FmwCheckRow({super.key, required this.label, this.detail, required this.checked, required this.onChanged});

  final String label;
  final String? detail;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: checked,
      label: detail == null ? label : '$label $detail',
      excludeSemantics: true,
      onTap: () => onChanged(!checked),
      child: FmwInkWell(
        onTap: () => onChanged(!checked),
        radius: FmwRadii.sm,
        overlay: FmwColors.pressOverlayOnLight,
        builder: (context, _) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: FmwSizes.tapTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: FmwSpacing.s2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: checked ? FmwColors.ink : FmwColors.card,
                    borderRadius: BorderRadius.circular(FmwRadii.xs),
                    border: Border.all(
                      color: FmwColors.ink,
                      width: checked ? FmwBorders.selected : FmwBorders.control,
                    ),
                  ),
                  child: checked ? const Icon(FmwIcons.check, size: 20, color: FmwColors.paper) : null,
                ),
                const SizedBox(width: FmwSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: FmwType.bodyStrong),
                      if (detail != null) Text(detail!, style: FmwType.secondary),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
