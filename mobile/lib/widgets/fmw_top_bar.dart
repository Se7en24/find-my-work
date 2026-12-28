import 'package:flutter/material.dart';

import '../core/icons.dart';
import '../core/mode.dart';
import '../core/tokens.dart';
import '../core/typography.dart';
import '../l10n/app_localizations.dart';
import 'fmw_ink_well.dart';

/// Top bar (design system 5.10). Flat paper, at least 56 dp (grows with text
/// scale; never a fixed-height text container). Two variants:
/// [FmwTopBar.home] with the mode pill, area and bell, and [FmwTopBar.title]
/// with a back target and a title.
class FmwTopBar extends StatelessWidget {
  const FmwTopBar.home({
    super.key,
    required this.mode,
    this.onModeTap,
    required this.area,
    this.onBellTap,
    this.showBell = true,
    this.bellCount = 0,
  }) : title = null,
       onBack = null,
       trailing = const [];

  const FmwTopBar.title({super.key, required this.title, this.onBack, this.trailing = const []})
    : mode = null,
      onModeTap = null,
      area = null,
      onBellTap = null,
      showBell = false,
      bellCount = 0;

  final String? title;
  final VoidCallback? onBack;

  /// Buttons at the end of a title bar (the Report and Block menu).
  final List<Widget> trailing;
  final AppMode? mode;
  final VoidCallback? onModeTap;
  final String? area;
  final VoidCallback? onBellTap;
  final bool showBell;

  /// Unread alerts in this space: a small count on the bell (1 to 9, then 9+).
  final int bellCount;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: FmwSizes.topBar),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: FmwSizes.screenMargin, vertical: FmwSpacing.s1),
        child: title != null
            ? Row(
                children: [
                  if (onBack != null)
                    Semantics(
                      button: true,
                      label: l.topBarBack,
                      excludeSemantics: true,
                      onTap: onBack,
                      child: FmwInkWell(
                        onTap: onBack,
                        overlay: FmwColors.pressOverlayOnLight,
                        builder: (context, _) => const SizedBox(
                          width: FmwSizes.tapTarget,
                          height: FmwSizes.tapTarget,
                          child: Icon(FmwIcons.back, size: FmwSizes.icon, color: FmwColors.ink),
                        ),
                      ),
                    ),
                  Expanded(child: Text(title!, style: FmwType.title3)),
                  ...trailing,
                ],
              )
            : Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: ModePill(mode: mode!, onTap: onModeTap),
                    ),
                  ),
                  const SizedBox(width: FmwSpacing.s2),
                  // The area name yields to the mode pill when text is scaled up.
                  if (area != null && MediaQuery.textScalerOf(context).scale(14) <= 14 * 1.4)
                    Text(area!, maxLines: 1, style: FmwType.secondary),
                  if (showBell)
                    Semantics(
                      button: true,
                      label: bellCount > 0 ? '${l.navAlerts}, ${l.alertsBadgeSemantics(bellCount)}' : l.navAlerts,
                      excludeSemantics: true,
                      onTap: onBellTap,
                      child: FmwInkWell(
                        onTap: onBellTap,
                        overlay: FmwColors.pressOverlayOnLight,
                        builder: (context, _) => SizedBox(
                          width: FmwSizes.tapTarget,
                          height: FmwSizes.tapTarget,
                          child: Stack(
                            alignment: Alignment.center,
                            clipBehavior: Clip.none,
                            children: [
                              const Icon(FmwIcons.alerts, size: FmwSizes.icon, color: FmwColors.ink),
                              if (bellCount > 0)
                                Positioned(
                                  right: 2,
                                  top: 4,
                                  child: Container(
                                    constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                                    padding: const EdgeInsets.symmetric(horizontal: 5),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(color: FmwColors.ink, borderRadius: BorderRadius.circular(FmwRadii.pill)),
                                    child: Text(
                                      bellCount > 9 ? '9+' : '$bellCount',
                                      style: FmwType.caption.copyWith(color: FmwColors.card, height: 1),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

/// Mode label (5.10, decision D19): seeker lime fill, ink text "Finding work";
/// employer blue fill, white text "Hiring". By default it is only a label that
/// tells the user which space they are in; the switch lives in the Me tab.
/// Passing [onTap] makes it a button with a chevron (kept for the gallery and
/// for a possible future shortcut), but the shipped screens do not pass it.
class ModePill extends StatelessWidget {
  const ModePill({super.key, required this.mode, this.onTap});

  final AppMode mode;
  final VoidCallback? onTap;

  /// A plain label has no ink well at all (D19, S1-40): no ripple, no focus
  /// ring, no tap target. Only the opt-in button variant is interactive.
  Widget _wrap(bool interactive, {required Widget Function(BuildContext, bool) builder}) {
    if (!interactive) return Builder(builder: (context) => builder(context, false));
    return FmwInkWell(onTap: onTap, radius: FmwRadii.pill, builder: builder);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final m = FmwMode.of(mode);
    final text = mode == AppMode.seeker ? l.modeSeeker : l.modeEmployer;
    final interactive = onTap != null;
    return Semantics(
      button: interactive,
      label: interactive ? l.modePillSemantics(text) : l.spaceLabelSemantics(text),
      excludeSemantics: true,
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: FmwSizes.tapTarget),
        child: Center(
          widthFactor: 1,
          child: _wrap(
            interactive,
            builder: (context, pressed) => ConstrainedBox(
              constraints: const BoxConstraints(minHeight: FmwSizes.chipVisual),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: pressed ? m.accentPressed : m.accent,
                  borderRadius: BorderRadius.circular(FmwRadii.pill),
                  // Mark the pill edge so it reads on paper without relying on lime.
                  border: Border.all(
                    color: mode == AppMode.seeker ? FmwColors.ink : m.accent,
                    width: FmwBorders.control,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: FmwSpacing.s3, vertical: FmwSpacing.s1),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(text, style: FmwType.secondaryStrong.copyWith(color: m.onAccent)),
                      ),
                      if (interactive) ...[
                        const SizedBox(width: FmwSpacing.s1),
                        Icon(FmwIcons.chevronDown, size: 16, color: m.onAccent),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
