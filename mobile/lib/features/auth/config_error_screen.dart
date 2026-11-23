import 'package:flutter/material.dart';

import '../../core/icons.dart';
import '../../core/mode.dart';
import '../../core/theme.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/status_banner.dart';

/// Shown instead of the app when the build has no publishable key (or the
/// backend client cannot start). A clear on-screen state, not a crash.
class ConfigErrorApp extends StatelessWidget {
  const ConfigErrorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildFmwTheme(AppMode.seeker),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const ConfigErrorScreen(),
    );
  }
}

class ConfigErrorScreen extends StatelessWidget {
  const ConfigErrorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: FmwColors.paper,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(FmwSizes.screenMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: FmwSpacing.s6),
              const Icon(FmwIcons.warning, size: 40, color: FmwColors.warning),
              const SizedBox(height: FmwSpacing.s4),
              Semantics(header: true, child: Text(l.configErrorTitle, style: FmwType.title1)),
              const SizedBox(height: FmwSpacing.s3),
              StatusBanner(message: l.configErrorBody),
            ],
          ),
        ),
      ),
    );
  }
}
