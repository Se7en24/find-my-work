import 'package:flutter/material.dart';

import '../core/tokens.dart';

/// Centres content at the 560 dp max width (design system 3.5) with the 16 dp
/// screen margin, and respects the top safe area. Tabs sit inside a Scaffold
/// whose bottom bar handles the bottom inset.
class ScreenFrame extends StatelessWidget {
  const ScreenFrame({super.key, this.topBar, required this.child});

  final Widget? topBar;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: FmwSizes.maxContentWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ?topBar,
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}
