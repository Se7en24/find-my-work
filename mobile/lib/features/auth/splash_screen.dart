import 'package:flutter/material.dart';

import '../../core/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_mark.dart';

/// Shown while a saved login is checked with the server (up to a few seconds).
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: FmwColors.paper,
      body: Center(
        child: Semantics(
          label: l.commonLoading,
          liveRegion: true,
          child: const FmwMark(size: 72),
        ),
      ),
    );
  }
}
