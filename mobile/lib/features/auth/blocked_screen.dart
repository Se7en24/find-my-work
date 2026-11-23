import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/session.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/onboarding_scaffold.dart';

/// Banned, suspended or deletion-pending account: neutral and the same for
/// both spaces (S1-23). Shown after the code was checked.
class BlockedScreen extends ConsumerWidget {
  const BlockedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    return OnboardingScaffold(
      title: l.blockedTitle,
      primaryLabel: l.meLogout,
      onPrimary: () => ref.read(sessionProvider.notifier).logout(),
      children: [
        const Align(alignment: Alignment.centerLeft, child: Icon(FmwIcons.info, size: 32, color: FmwColors.ink2)),
        const SizedBox(height: FmwSpacing.s3),
        Text(l.blockedBody),
      ],
    );
  }
}
