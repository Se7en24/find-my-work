import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../app/session.dart';
import '../../../core/icons.dart';
import '../../../core/tokens.dart';
import '../../../core/typography.dart';
import '../../../data/identity/models.dart';
import '../../../l10n/app_localizations.dart';
import '../../../widgets/fmw_button.dart';
import '../../../widgets/fmw_snackbar.dart';
import '../../../widgets/fmw_top_bar.dart';
import '../../../widgets/screen_frame.dart';
import '../../../widgets/skeleton.dart';
import '../../profile/employer_form.dart';
import '../../profile/profile_rules.dart';
import '../../seeker/feed/feed_parts.dart' show StatusBlock;

/// A pin moved further than this is a checked change (D30). The server judges;
/// the app uses it only to warn before saving.
const double checkedPinMoveM = 100;

Duration? _noRetry(int retryCount, Object error) => null;

/// The owner's own details, exact pin included: in memory only, dropped when
/// the screen closes.
final hiringDetailsProvider = FutureProvider.autoDispose<HiringDetails>(
  (ref) => ref.watch(identityApiProvider).getMyHiringDetails(),
  retry: _noRetry,
);

double metresBetween(GeoPoint a, GeoPoint b) {
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(b.lat - a.lat);
  final dLng = rad(b.lng - a.lng);
  final h =
      math.pow(math.sin(dLat / 2), 2) + math.cos(rad(a.lat)) * math.cos(rad(b.lat)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * 6371000 * math.asin(math.min(1, math.sqrt(h.toDouble())));
}

enum CheckedField { name, kind, place }

/// Which of the checked fields differ from the approved details. Name ignores
/// case and extra spaces; address ignores case and spaces (the server's rules).
List<CheckedField> checkedChanges(HiringValues approved, EmployerFormValue next) {
  String name(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
  String address(String s) => s.toLowerCase().replaceAll(RegExp(r'\s'), '');
  final moved = approved.point == null || metresBetween(approved.point!, next.pin) > checkedPinMoveM;
  return [
    if (name(approved.businessName) != name(next.name)) CheckedField.name,
    if (approved.type != next.type) CheckedField.kind,
    if (moved || address(approved.addressText) != address(next.address)) CheckedField.place,
  ];
}

/// Edit employer details (new in D30). While approved, changing a checked field
/// warns BEFORE anything is sent that posting will pause. While rejected the
/// button reads "Send again" and works with no edit.
class HiringDetailsScreen extends ConsumerWidget {
  const HiringDetailsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final details = ref.watch(hiringDetailsProvider);
    void back() => context.canPop() ? context.pop() : context.go(Routes.employerMe);

    final value = details.value;
    if (value == null) {
      return Scaffold(
        backgroundColor: FmwColors.paper,
        body: ScreenFrame(
          topBar: FmwTopBar.title(title: l.hiringDetailsTitle, onBack: back),
          child: details.hasError
              ? Center(
                  child: SingleChildScrollView(
                    child: StatusBlock(
                      icon: FmwIcons.error,
                      title: l.hiringDetailsLoadError,
                      body: '',
                      actions: [
                        FmwButton(
                          label: l.commonRetry,
                          kind: FmwButtonKind.secondary,
                          expand: false,
                          onPressed: () => ref.invalidate(hiringDetailsProvider),
                        ),
                      ],
                    ),
                  ),
                )
              : const Padding(
                  padding: EdgeInsets.all(FmwSizes.screenMargin),
                  child: SkeletonScope(child: SkeletonJobCard()),
                ),
        ),
      );
    }

    final approval = ref.watch(sessionProvider.select((s) => s.me?.employer?.approval));
    final state = approval?.state ?? value.state;
    final gated = approval?.required ?? false;
    final shown = value.pending ?? value.current;
    final refused = state == ApprovalState.rejected || state == ApprovalState.recheckRejected;
    final recheck = state == ApprovalState.recheck || state == ApprovalState.recheckRejected;

    return EmployerProfileForm(
      title: l.hiringDetailsTitle,
      submitLabel: refused && (approval?.canResubmit ?? true) ? l.approvalSendAgain : l.hiringDetailsSave,
      intro: gated && recheck ? l.approvalOldShown : null,
      initial: shown,
      reviewNote: gated && state == ApprovalState.approved ? l.approvalEditNote : '',
      onBack: back,
      // The warning comes before anything is sent (UX approval 3.5).
      confirm: (v) async {
        if (!gated || state != ApprovalState.approved) return true;
        final changed = checkedChanges(value.current, v);
        return changed.isEmpty || await _warn(context, changed) == true;
      },
      onSubmit: (v) => _save(context, ref, shown, state, approval?.canResubmit ?? false, v),
    );
  }

  Future<WriteResult> _save(
    BuildContext context,
    WidgetRef ref,
    HiringValues shown,
    ApprovalState? state,
    bool canResubmit,
    EmployerFormValue v,
  ) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final api = ref.read(identityApiProvider);
    final session = ref.read(sessionProvider.notifier);
    final refused = state == ApprovalState.rejected || state == ApprovalState.recheckRejected;

    if (refused && canResubmit && checkedChanges(shown, v).isEmpty) {
      // "Send again" with nothing changed: the team may have been wrong.
      await api.requestEmployerReview();
    } else {
      final moved = shown.point == null || metresBetween(shown.point!, v.pin) > checkedPinMoveM;
      final areas = ref.read(areasProvider).value ?? const <Area>[];
      final result = await api.updateHiringDetails(
        HiringUpdate(
          businessName: v.name,
          type: v.type,
          addressText: v.address,
          point: v.pin,
          // A pin that did not really move keeps its area (an area change counts as an address change).
          areaId: moved ? nearestArea(areas, v.pin)?.id : shown.areaId,
        ),
      );
      if (result.textRejected) return WriteResult.textRejected;
    }
    showFmwSnackOn(messenger, l.hiringDetailsSaved);
    router.canPop() ? router.pop() : router.go(Routes.posts);
    // The card on My Posts reads the new status.
    unawaited(session.refresh().catchError((Object _) {}));
    return WriteResult.ok;
  }

  Future<bool?> _warn(BuildContext context, List<CheckedField> changed) {
    final l = AppLocalizations.of(context);
    String word(CheckedField f) => switch (f) {
      CheckedField.name => l.approvalFieldName,
      CheckedField.kind => l.approvalFieldKind,
      CheckedField.place => l.approvalFieldPlace,
    };
    final fields = changed.map(word).reduce((a, b) => l.approvalListJoin(a, b));
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: FmwColors.card,
        scrollable: true,
        title: Text(l.approvalWarnTitle, style: FmwType.title2),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.approvalWarnChanged(fields), style: FmwType.bodyStrong),
            const SizedBox(height: FmwSpacing.s2),
            Text(l.approvalWarnBody, style: FmwType.body),
            const SizedBox(height: FmwSpacing.s2),
            Text(l.approvalWarnJobs, style: FmwType.body),
            const SizedBox(height: FmwSpacing.s4),
            // Two buttons of equal size; "Keep editing" takes first focus.
            Focus(
              autofocus: true,
              child: FmwButton(
                label: l.approvalWarnKeep,
                kind: FmwButtonKind.secondary,
                onPressed: () => Navigator.of(ctx).pop(false),
              ),
            ),
            const SizedBox(height: FmwSpacing.s2),
            FmwButton(
              label: l.approvalWarnSave,
              kind: FmwButtonKind.secondary,
              onPressed: () => Navigator.of(ctx).pop(true),
            ),
          ],
        ),
      ),
    );
  }
}
