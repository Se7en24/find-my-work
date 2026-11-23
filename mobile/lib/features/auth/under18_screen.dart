import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/session.dart';
import '../../core/app_config.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/onboarding_scaffold.dart';

/// S18: calm and polite. No illustration, no blame. Back does nothing; the
/// only action is "Log out".
class Under18Screen extends ConsumerWidget {
  const Under18Screen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return OnboardingScaffold(
      title: l.under18Title,
      onSystemBack: () {},
      primaryLabel: l.meLogout,
      onPrimary: () => ref.read(sessionProvider.notifier).logout(),
      children: [
        const Align(alignment: Alignment.centerLeft, child: Icon(FmwIcons.info, size: 32, color: FmwColors.ink2)),
        const SizedBox(height: FmwSpacing.s3),
        Text(l.under18Body(AppConfig.appName)),
      ],
    );
  }
}
