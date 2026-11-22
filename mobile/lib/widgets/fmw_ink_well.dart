import 'package:flutter/material.dart';

import '../core/tokens.dart';

/// Flat press feedback and the 2 dp focus ring with a 2 dp paper gap
/// (design system 5.0 and conventions of section 5). No ripple.
///
/// [builder] receives the pressed state so solid controls can swap their fill;
/// flat controls pass [overlay] and get a colour wash while pressed.
class FmwInkWell extends StatefulWidget {
  const FmwInkWell({
    super.key,
    required this.onTap,
    required this.builder,
    this.radius = FmwRadii.md,
    this.overlay,
    this.onLongPress,
  });

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget Function(BuildContext context, bool pressed) builder;
  final double radius;
  final Color? overlay;

  @override
  State<FmwInkWell> createState() => _FmwInkWellState();
}

class _FmwInkWellState extends State<FmwInkWell> {
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(widget.radius);
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: widget.onTap,
            onLongPress: widget.onLongPress,
            borderRadius: radius,
            splashFactory: NoSplash.splashFactory,
            highlightColor: Colors.transparent,
            hoverColor: Colors.transparent,
            focusColor: Colors.transparent,
            onHighlightChanged: (v) => setState(() => _pressed = v),
            onFocusChange: (v) => setState(() => _focused = v),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                color: _pressed && widget.overlay != null ? widget.overlay : null,
                borderRadius: radius,
              ),
              child: widget.builder(context, _pressed),
            ),
          ),
        ),
        if (_focused)
          Positioned(
            left: -4,
            top: -4,
            right: -4,
            bottom: -4,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(widget.radius + 4),
                  border: Border.all(color: FmwColors.focusRing, width: FmwBorders.focus),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(FmwBorders.focus),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(widget.radius + 2),
                      border: Border.all(color: FmwColors.focusGap, width: FmwBorders.focus),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
