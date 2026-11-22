import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/icons.dart';
import '../core/tokens.dart';
import '../core/typography.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import 'fmw_ink_well.dart';

/// Notification row (design system 5.15): 72 dp minimum, 40 dp sage circle,
/// title, context, time. Unread = 8 dp ink dot AND bold title AND the word
/// "New", so it never relies on colour.
class AlertRow extends StatelessWidget {
  const AlertRow({super.key, required this.item, this.onTap});

  final AlertItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final titleStyle = item.unread ? FmwType.bodyStrong : FmwType.body;
    return Semantics(
      button: onTap != null,
      label: [if (item.unread) l.alertNew, item.title, item.context, FmwFormat.time(item.when)].join(', '),
      excludeSemantics: true,
      onTap: onTap,
      child: FmwInkWell(
        onTap: onTap,
        radius: FmwRadii.sm,
        overlay: FmwColors.pressOverlayOnLight,
        builder: (context, pressed) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: FmwSpacing.s3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: FmwSizes.avatar,
                  height: FmwSizes.avatar,
                  decoration: const BoxDecoration(color: FmwColors.sage, shape: BoxShape.circle),
                  child: const Icon(FmwIcons.alerts, size: FmwSizes.icon, color: FmwColors.ink),
                ),
                const SizedBox(width: FmwSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title, style: titleStyle),
                      Text(item.context, style: FmwType.secondary),
                    ],
                  ),
                ),
                const SizedBox(width: FmwSpacing.s2),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(FmwFormat.time(item.when), style: FmwType.caption),
                    if (item.unread) ...[
                      const SizedBox(height: FmwSpacing.s1),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 8,
                            height: 8,
                            child: DecoratedBox(
                              decoration: BoxDecoration(color: FmwColors.ink, shape: BoxShape.circle),
                            ),
                          ),
                          const SizedBox(width: FmwSpacing.s1),
                          Text(l.alertNew, style: FmwType.caption.copyWith(color: FmwColors.ink)),
                        ],
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
