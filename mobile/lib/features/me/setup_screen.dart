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
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/leave_dialog.dart';
import '../profile/employer_form.dart';
import '../profile/profile_rules.dart';
import '../profile/seeker_form.dart';

/// S21 one-time setup of the other space. Date of birth, phone and consent are
/// never asked again. "Save and switch" creates the profile and lands the user
/// in the new space; leaving changes nothing.
class SetupScreen extends ConsumerWidget {
  const SetupScreen({super.key, required this.mode});

  final AppMode mode;

  Future<WriteResult> _save(BuildContext context, WidgetRef ref, SpaceSetupInput input) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final session = ref.read(sessionProvider.notifier);
    final container = ProviderScope.containerOf(context, listen: false);
    WriteResult r;
    try {
      r = await ref.read(identityApiProvider).setupSpace(input);
    } on ApiError catch (e) {
      if (e.code == ApiErrorCode.alreadySetUp) {
        r = WriteResult.ok;
      } else {
        rethrow;
      }
    }
    if (r != WriteResult.ok) return r;
    await session.spaceSetUp(mode);
    final waiting = mode == AppMode.employer && hiringGateOf(container.read(hiringApprovalProvider)) == HiringGate.waiting;
    if (context.mounted) context.go(waiting ? Routes.approvalSent : Routes.homeFor(mode));
    showFmwSnackOn(messenger, mode == AppMode.employer ? l.setupSavedHiring : l.setupSavedFinding);
    return r;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);

    Future<void> leave() async {
      final go = await showFmwConfirm(
        context,
        title: l.setupLeaveTitle,
        body: l.setupLeaveBody,
        stayLabel: l.setupLeaveStay,
        goLabel: l.setupLeaveGo,
      );
      if (go && context.mounted) context.pop();
    }

    if (mode == AppMode.seeker) {
      return SeekerProfileForm(
        title: l.setupTitleFinding,
        intro: l.setupSavedLine,
        submitLabel: l.setupSave,
        setup: true,
        onBack: leave,
        onSystemBack: leave,
        onSubmit: (v) => _save(
          context,
          ref,
          SpaceSetupInput.seeker(skills: v.skills, radiusKm: v.radiusKm, areaId: v.area.id, point: v.area.centre),
        ),
      );
    }
    final gated = ref.watch(publicConfigProvider).value?.approval.required ?? false;
    return EmployerProfileForm(
      title: l.setupTitleHiring,
      intro: l.setupSavedLine,
      submitLabel: gated ? l.approvalSend : l.setupSave,
      onBack: leave,
      onSystemBack: leave,
      onSubmit: (v) {
        final areas = ref.read(areasProvider).value ?? const <Area>[];
        return _save(
          context,
          ref,
          SpaceSetupInput.employer(
            businessName: v.name,
            businessType: v.type,
            point: v.pin,
            addressText: v.address,
            areaId: nearestArea(areas, v.pin)?.id,
          ),
        );
      },
    );
  }
}
