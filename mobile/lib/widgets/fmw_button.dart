import 'package:flutter/material.dart';

import '../core/mode.dart';
import '../core/tokens.dart';
import '../core/typography.dart';
import '../l10n/app_localizations.dart';
import 'fmw_ink_well.dart';

enum FmwButtonKind { primary, secondary, text }

/// Primary / secondary / text button (design system 5.1).
///
/// Primary takes the mode colourway (graphite + lime label for seekers, blue +
/// white label for employers). Set [serious] on cancel / compensation /
/// reliability screens: graphite in both modes, lime label (seeker) or white
/// label (employer).
class FmwButton extends StatelessWidget {
  const FmwButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = FmwButtonKind.primary,
    this.icon,
    this.loading = false,
    this.serious = false,
    this.disabledReason,
    this.hint,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final FmwButtonKind kind;
  final IconData? icon;
  final bool loading;
  final bool serious;

  /// Why the button is disabled. Shown by the caller on screen and exposed as
  /// the Semantics hint (disabled is never the only signal).
  final String? disabledReason;

  /// An extra screen reader hint while the button is on.
  final String? hint;
  final bool expand;

  bool get _enabled => onPressed != null && !loading;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final m = context.fmw;
    final double minHeight = switch (kind) {
      FmwButtonKind.primary => FmwSizes.buttonPrimary,
      _ => FmwSizes.buttonSecondary,
    };

    return Semantics(
      // Its own node: a lone button must not melt into the text around it.
      container: true,
      button: true,
      enabled: _enabled,
      label: loading ? '$label, ${l.commonLoading}' : label,
      hint: _enabled ? hint : disabledReason,
      excludeSemantics: true,
      onTap: _enabled ? onPressed : null,
      child: FmwInkWell(
        onTap: _enabled ? onPressed : null,
        radius: FmwRadii.md,
        overlay: kind == FmwButtonKind.primary ? null : FmwColors.pressOverlayOnLight,
        builder: (context, pressed) {
          final (bg, fg, border) = _colors(m, pressed);
          final style = (kind == FmwButtonKind.text ? FmwType.labelSmall : FmwType.label).copyWith(color: fg);
          final content = Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: FmwSizes.icon, color: fg), const SizedBox(width: FmwSpacing.s2)],
              Flexible(
                child: Text(label, style: style, textAlign: TextAlign.center),
              ),
            ],
          );
          return ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: minHeight,
              minWidth: kind == FmwButtonKind.text ? FmwSizes.tapTarget : (expand ? 0 : 120),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(FmwRadii.md), border: border),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: kind == FmwButtonKind.text ? FmwSpacing.s3 : FmwSpacing.s4,
                  vertical: FmwSpacing.s2,
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Opacity(opacity: loading ? 0 : 1, child: content),
                    if (loading)
                      SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5, color: fg)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  (Color, Color, Border?) _colors(FmwMode m, bool pressed) {
    switch (kind) {
      case FmwButtonKind.primary:
        if (!_enabled && !loading) return (FmwColors.disabledBg, FmwColors.disabledFg, null);
        if (serious) {
          final fg = m.mode == AppMode.seeker ? FmwColors.lime : FmwColors.card;
          return (pressed ? FmwColors.inkPressed : FmwColors.ink, fg, null);
        }
        return (pressed ? m.primaryBgPressed : m.primaryBg, m.primaryFg, null);
      case FmwButtonKind.secondary:
        if (!_enabled && !loading) {
          return (
            FmwColors.card,
            FmwColors.disabledFg,
            Border.all(color: FmwColors.hairline, width: FmwBorders.control),
          );
        }
        return (
          FmwColors.card,
          FmwColors.ink,
          Border.all(color: pressed ? FmwColors.ink : FmwColors.edge, width: FmwBorders.control),
        );
      case FmwButtonKind.text:
        return (Colors.transparent, _enabled ? m.link : FmwColors.disabledFg, null);
    }
  }
}
