import 'package:flutter/material.dart';

import '../core/icons.dart';
import '../core/mode.dart';
import '../core/tokens.dart';
import '../core/typography.dart';
import 'fmw_ink_well.dart';

class FmwNavItem {
  const FmwNavItem({
    required this.icon,
    required this.label,
    this.badgeCount = 0,
    this.badgeSemantics,
    this.dot = false,
  });
  final IconData icon;
  final String label;
  final int badgeCount;

  /// A small dot with no number (something needs the person's attention).
  final bool dot;

  /// Spoken form of the badge, e.g. "3 new alerts".
  final String? badgeSemantics;
}

/// Bottom navigation (design system 5.9). Custom, not NavigationBar, because of
/// the raised centre Post button and the pill geometry.
///
/// Seeker: 4 items, lime pill behind the active icon. Employer: 4 items with
/// [raisedIndex] drawn as a 56 dp blue square rising 16 dp above the bar with
/// a 4 dp paper ring. Active state = pill + bold label, not colour alone.
class FmwBottomBar extends StatelessWidget {
  const FmwBottomBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
    this.raisedIndex,
  });

  final List<FmwNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  final int? raisedIndex;

  @override
  Widget build(BuildContext context) {
    final m = context.fmw;
    const raise = FmwSizes.postButtonRaise + 4; // plus the 4 dp ring
    final hasRaised = raisedIndex != null;

    return ColoredBox(
      color: FmwColors.paper,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: EdgeInsets.only(top: hasRaised ? raise : 0),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: FmwColors.card,
                border: Border(top: BorderSide(color: FmwColors.hairline)),
              ),
              child: SafeArea(
                top: false,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: FmwSizes.bottomNav),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < items.length; i++)
                        Expanded(
                          child: _Item(
                            item: items[i],
                            active: i == currentIndex,
                            raised: i == raisedIndex,
                            mode: m,
                            onTap: () => onTap(i),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (hasRaised)
            Positioned.fill(
              child: Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: i == raisedIndex
                          ? Align(
                              alignment: Alignment.topCenter,
                              child: ExcludeSemantics(
                                child: _PostButton(mode: m, onTap: () => onTap(i)),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({
    required this.item,
    required this.active,
    required this.raised,
    required this.mode,
    required this.onTap,
  });

  final FmwNavItem item;
  final bool active;
  final bool raised;
  final FmwMode mode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final labelStyle = FmwType.labelSmall.copyWith(
      color: active || raised ? FmwColors.ink : FmwColors.ink2,
      fontWeight: active || raised ? FontWeight.w700 : FontWeight.w600,
      fontVariations: [FontVariation('wght', active || raised ? 700 : 600)],
    );

    Widget iconArea;
    if (raised) {
      iconArea = const SizedBox(height: 32);
    } else {
      iconArea = Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          AnimatedContainer(
            duration: FmwMotion.fast,
            width: 56,
            height: 32,
            decoration: BoxDecoration(
              color: active ? mode.navActiveFill : Colors.transparent,
              borderRadius: BorderRadius.circular(FmwRadii.pill),
            ),
            alignment: Alignment.center,
            child: Icon(item.icon, size: FmwSizes.icon, color: active ? mode.navActiveIcon : FmwColors.ink2),
          ),
          if (item.dot && item.badgeCount == 0)
            const Positioned(
              right: 6,
              top: -2,
              child: SizedBox(
                width: 12,
                height: 12,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: FmwColors.warning,
                    shape: BoxShape.circle,
                    border: Border.fromBorderSide(BorderSide(color: FmwColors.paper, width: 2)),
                  ),
                ),
              ),
            ),
          if (item.badgeCount > 0)
            Positioned(
              right: 0,
              top: -4,
              child: Container(
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                padding: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: FmwColors.ink, borderRadius: BorderRadius.circular(FmwRadii.pill)),
                child: Text(
                  item.badgeCount > 9 ? '9+' : '${item.badgeCount}',
                  style: FmwType.caption.copyWith(color: FmwColors.card, height: 1),
                ),
              ),
            ),
        ],
      );
    }

    return Semantics(
      button: true,
      selected: active,
      label: (item.badgeCount > 0 || item.dot) && item.badgeSemantics != null
          ? '${item.label}, ${item.badgeSemantics}'
          : item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: FmwInkWell(
        onTap: onTap,
        radius: FmwRadii.md,
        overlay: raised ? null : FmwColors.pressOverlayOnLight,
        builder: (context, pressed) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: FmwSizes.bottomNav),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(FmwSpacing.s1, FmwSpacing.s2, FmwSpacing.s1, FmwSpacing.s2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                iconArea,
                const SizedBox(height: FmwSpacing.s1),
                Text(item.label, textAlign: TextAlign.center, style: labelStyle),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 56 dp rounded square, 4 dp paper ring, the only shadow in the app.
class _PostButton extends StatelessWidget {
  const _PostButton({required this.mode, required this.onTap});
  final FmwMode mode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: FmwSizes.postButton + 8,
      height: FmwSizes.postButton + 8,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: FmwColors.paper, borderRadius: BorderRadius.circular(FmwRadii.lg + 4)),
      child: SizedBox(
        width: FmwSizes.postButton,
        height: FmwSizes.postButton,
        child: FmwInkWell(
          onTap: onTap,
          radius: FmwRadii.lg,
          builder: (context, pressed) => DecoratedBox(
            decoration: BoxDecoration(
              color: pressed ? mode.accentPressed : mode.accent,
              borderRadius: BorderRadius.circular(FmwRadii.lg),
              boxShadow: const [BoxShadow(color: Color(0x291B1F24), offset: Offset(0, 2), blurRadius: 4)],
            ),
            child: Center(
              child: Icon(FmwIcons.plus, size: FmwSizes.iconCard, color: mode.onAccent),
            ),
          ),
        ),
      ),
    );
  }
}
