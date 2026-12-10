import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/hiring.dart';
import '../../app/router.dart';
import '../../app/session.dart';
import '../../core/mode.dart';
import '../../data/identity/api_error.dart';
import '../../data/identity/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/leave_dialog.dart';
import '../profile/employer_form.dart';
import '../profile/profile_rules.dart';
import '../profile/seeker_form.dart';

/// K01 or E01 in the sign-up path. Saving sends the whole draft (date of
/// birth, home space, profile) to complete_onboarding in one call; the server
/// then reports the next step and the router moves on.
class OnboardingProfileScreen extends ConsumerWidget {
  const OnboardingProfileScreen({super.key});

  Future<WriteResult> _finish(WidgetRef ref, OnboardingInput input) async {
    final api = ref.read(identityApiProvider);
    final session = ref.read(sessionProvider.notifier);
    WriteResult r;
    try {
      r = await api.completeOnboarding(input);
    } on ApiError catch (e) {
      if (e.code == ApiErrorCode.alreadyOnboarded || e.code == ApiErrorCode.consentRequired) {
        await session.refresh();
        return WriteResult.ok;
      }
      rethrow;
    }
    if (r == WriteResult.ageNotEligible) {
      session.markUnder18();
    } else if (r == WriteResult.ok) {
      ref.read(onboardingDraftProvider.notifier).clear();
      await session.refresh();
    }
    return r;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final draft = ref.watch(onboardingDraftProvider);
    final dob = draft.dateOfBirth;
    final mode = draft.mode;
    if (dob == null || mode == null) return const SizedBox.shrink();

    Future<void> leave() async {
      final go = await showFmwConfirm(
        context,
        title: l.onboardingLeaveTitle,
        body: l.onboardingLeaveBody,
        stayLabel: l.onboardingLeaveStay,
        goLabel: l.onboardingLeaveGo,
      );
      if (go) await ref.read(sessionProvider.notifier).logout();
    }

    if (mode == AppMode.seeker) {
      return SeekerProfileForm(
        title: l.seekerProfileTitle,
        submitLabel: l.commonContinue,
        onBack: () => context.pop(),
        onSystemBack: leave,
        onSubmit: (v) => _finish(
          ref,
          OnboardingInput(
            mode: AppMode.seeker,
            displayName: v.name,
            dateOfBirth: dob,
            areaId: v.area.id,
            point: v.area.centre,
            skills: v.skills,
            radiusKm: v.radiusKm,
          ),
        ),
      );
    }
    final gated = ref.watch(publicConfigProvider).value?.approval.required ?? false;
    return EmployerProfileForm(
      title: l.employerProfileTitle,
      submitLabel: gated ? l.approvalSend : l.commonContinue,
      onBack: () => context.pop(),
      onSystemBack: leave,
      onSubmit: (v) async {
        final areas = ref.read(areasProvider).value ?? const <Area>[];
        final router = GoRouter.of(context);
        final container = ProviderScope.containerOf(context, listen: false);
        final result = await _finish(
          ref,
          OnboardingInput(
            mode: AppMode.employer,
            displayName: v.name,
            dateOfBirth: dob,
            areaId: nearestArea(areas, v.pin)?.id,
            point: v.pin,
            businessName: v.name,
            businessType: v.type,
            addressText: v.address,
          ),
        );
        // E20 once: the details are with the team.
        if (result == WriteResult.ok && hiringGateOf(container.read(hiringApprovalProvider)) == HiringGate.waiting) {
          router.go(Routes.approvalSent);
        }
        return result;
      },
    );
  }
}
