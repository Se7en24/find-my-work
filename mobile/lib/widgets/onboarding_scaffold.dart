import 'dart:async';

import 'package:flutter/material.dart';

import '../core/icons.dart';
import '../core/tokens.dart';
import '../core/typography.dart';
import '../l10n/app_localizations.dart';
import 'fmw_button.dart';
import 'fmw_ink_well.dart';
import 'status_banner.dart';

/// Page frame for every sign-up and setup screen (UX 2.1.0): no bottom bar,
/// content scrolls, and the primary button sits in a sticky bar that rises
/// with the keyboard. It shows, in this order above the button: an error
/// banner, a "Taking longer than usual." line after 8 s of saving, and the
/// visible reason line while the button is disabled.
class OnboardingScaffold extends StatelessWidget {
  const OnboardingScaffold({
    super.key,
    this.title,
    required this.children,
    this.primaryLabel,
    this.onPrimary,
    this.loading = false,
    this.disabledReason,
    this.errorMessage,
    this.onBack,
    this.onSystemBack,
    this.extraActions = const [],
    this.titleStyle,
  });

  /// Heading, announced as a header. Null when the body supplies its own.
  final String? title;
  final TextStyle? titleStyle;
  final List<Widget> children;

  /// Null hides the sticky button altogether.
  final String? primaryLabel;

  /// Null disables the button (the reason line then explains why).
  final VoidCallback? onPrimary;
  final bool loading;
  final String? disabledReason;
  final String? errorMessage;

  /// Shows the back arrow when set.
  final VoidCallback? onBack;

  /// Handles the system back gesture. When set, the screen never pops by
  /// itself (used for the "Leave sign up?" dialog). When null the screen pops.
  final VoidCallback? onSystemBack;

  /// Text buttons below the primary one (for example "Not now").
  final List<Widget> extraActions;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final disabledByReason = onPrimary == null && !loading && disabledReason != null;
    return PopScope(
      canPop: onSystemBack == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onSystemBack?.call();
      },
      child: Scaffold(
        backgroundColor: FmwColors.paper,
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: FmwSizes.maxContentWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (onBack != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: FmwSpacing.s2),
                        child: Semantics(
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
                      ),
                    ),
                  Expanded(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(
                        FmwSizes.screenMargin,
                        onBack == null ? FmwSpacing.s6 : FmwSpacing.s2,
                        FmwSizes.screenMargin,
                        FmwSpacing.s4,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (title != null) ...[
                            Semantics(
                              header: true,
                              child: Text(title!, style: titleStyle ?? FmwType.title1),
                            ),
                            const SizedBox(height: FmwSpacing.s3),
                          ],
                          ...children,
                        ],
                      ),
                    ),
                  ),
                  if (primaryLabel != null || extraActions.isNotEmpty)
                    DecoratedBox(
                      decoration: const BoxDecoration(
                        color: FmwColors.paper,
                        border: Border(top: BorderSide(color: FmwColors.hairline, width: FmwBorders.hairline)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          FmwSizes.screenMargin,
                          FmwSpacing.s3,
                          FmwSizes.screenMargin,
                          FmwSpacing.s3,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (errorMessage != null) ...[
                              StatusBanner(message: errorMessage!),
                              const SizedBox(height: FmwSpacing.s3),
                            ],
                            SlowHint(active: loading),
                            if (disabledByReason) ...[
                              Text(disabledReason!, style: FmwType.secondary),
                              const SizedBox(height: FmwSpacing.s2),
                            ],
                            if (primaryLabel != null)
                              FmwButton(
                                label: primaryLabel!,
                                onPressed: onPrimary,
                                loading: loading,
                                disabledReason: disabledReason,
                              ),
                            ...extraActions,
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Taking longer than usual." appears after 8 s of waiting (UX 2.1.0).
class SlowHint extends StatefulWidget {
  const SlowHint({super.key, required this.active});
  final bool active;

  @override
  State<SlowHint> createState() => _SlowHintState();
}

class _SlowHintState extends State<SlowHint> {
  Timer? _timer;
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(SlowHint old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) _sync();
  }

  void _sync() {
    _timer?.cancel();
    _slow = false;
    if (widget.active) {
      _timer = Timer(const Duration(seconds: 8), () {
        if (mounted) setState(() => _slow = true);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active || !_slow) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: FmwSpacing.s2),
      child: Semantics(
        liveRegion: true,
        child: Text(AppLocalizations.of(context).commonSlow, style: FmwType.secondary),
      ),
    );
  }
}
