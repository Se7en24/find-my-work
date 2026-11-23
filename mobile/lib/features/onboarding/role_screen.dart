import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/session.dart';
import '../../core/mode.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/leave_dialog.dart';
import '../../widgets/mode_card.dart';
import '../../widgets/onboarding_scaffold.dart';

/// S06 Home space: two big cards, neither selected on arrival, "Continue"
/// confirms. The choice is held until the profile is saved (the server creates
/// the home space and sets it as the last space in one call).
class RoleScreen extends ConsumerWidget {
  const RoleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final mode = ref.watch(onboardingDraftProvider.select((d) => d.mode));
    final notifier = ref.read(onboardingDraftProvider.notifier);
    return OnboardingScaffold(
      title: l.spaceTitle,
      onBack: () => context.pop(),
      onSystemBack: () async {
        final go = await showFmwConfirm(
          context,
          title: l.onboardingLeaveTitle,
          body: l.onboardingLeaveBody,
          stayLabel: l.onboardingLeaveStay,
          goLabel: l.onboardingLeaveGo,
        );
        if (go) await ref.read(sessionProvider.notifier).logout();
      },
      primaryLabel: l.commonContinue,
      onPrimary: mode == null ? null : () => context.push(Routes.profile),
      disabledReason: l.spacePick,
      children: [
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: l.spaceGroupSemantics,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FmwModeCard(
                title: l.modeSeekerTitle,
                body: l.modeSeekerBody,
                mode: AppMode.seeker,
                selected: mode == AppMode.seeker,
                onTap: () => notifier.setMode(AppMode.seeker),
              ),
              const SizedBox(height: FmwSpacing.s3),
              FmwModeCard(
                title: l.modeEmployerTitle,
                body: l.modeEmployerBody,
                mode: AppMode.employer,
                selected: mode == AppMode.employer,
                onTap: () => notifier.setMode(AppMode.employer),
              ),
            ],
          ),
        ),
        const SizedBox(height: FmwSpacing.s4),
        Text(l.spaceNote, style: FmwType.secondary),
      ],
    );
  }
}
