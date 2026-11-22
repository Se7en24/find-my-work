import 'package:flutter/material.dart';

import '../core/tokens.dart';
import '../l10n/app_localizations.dart';

/// Shares ONE pulse animation across every [SkeletonBox] below it (design
/// system 5.13). Opacity 1.0 to 0.6 and back over 1200 ms; static when the
/// platform asks to reduce motion. Flat colour, no gradient shader.
class SkeletonScope extends StatefulWidget {
  const SkeletonScope({super.key, required this.child});
  final Widget child;

  @override
  State<SkeletonScope> createState() => _SkeletonScopeState();
}

class _SkeletonScopeState extends State<SkeletonScope> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: FmwMotion.skeletonPulse);
  late final Animation<double> _opacity = Tween<double>(
    begin: 1,
    end: 0.6,
  ).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut));
  bool _reduce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.disableAnimationsOf(context);
    if (_reduce) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Semantics(
      label: l.commonLoading,
      container: true,
      child: ExcludeSemantics(
        child: _SkeletonAnimation(animation: _opacity, reduce: _reduce, child: widget.child),
      ),
    );
  }
}

class _SkeletonAnimation extends InheritedWidget {
  const _SkeletonAnimation({required this.animation, required this.reduce, required super.child});
  final Animation<double> animation;
  final bool reduce;

  @override
  bool updateShouldNotify(_SkeletonAnimation old) => old.animation != animation || old.reduce != reduce;
}

/// A flat skeleton block. Must sit below a [SkeletonScope] to pulse.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, required this.height, this.widthFactor});

  final double? width;
  final double height;
  final double? widthFactor;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_SkeletonAnimation>();
    Widget box = SizedBox(
      width: width,
      height: height,
      child: const DecoratedBox(
        decoration: BoxDecoration(
          color: FmwColors.skeleton,
          borderRadius: BorderRadius.all(Radius.circular(FmwRadii.xs)),
        ),
      ),
    );
    if (widthFactor != null) {
      box = FractionallySizedBox(widthFactor: widthFactor, alignment: Alignment.centerLeft, child: box);
    }
    if (scope == null || scope.reduce) return box;
    return FadeTransition(opacity: scope.animation, child: box);
  }
}

/// Skeleton shaped like a job card: title bar, pay block, two meta bars.
class SkeletonJobCard extends StatelessWidget {
  const SkeletonJobCard({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: FmwColors.card,
        borderRadius: BorderRadius.circular(FmwRadii.md),
        border: Border.all(color: FmwColors.hairline),
      ),
      child: const Padding(
        padding: EdgeInsets.all(FmwSpacing.s4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SkeletonBox(height: 18, widthFactor: 0.6),
            SizedBox(height: FmwSpacing.s3),
            SkeletonBox(height: 24, widthFactor: 0.35),
            SizedBox(height: FmwSpacing.s3),
            SkeletonBox(height: 14, widthFactor: 0.5),
            SizedBox(height: FmwSpacing.s2),
            SkeletonBox(height: 14, widthFactor: 0.4),
          ],
        ),
      ),
    );
  }
}
