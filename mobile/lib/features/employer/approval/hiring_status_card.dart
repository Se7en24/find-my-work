import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/employer_providers.dart';
import '../../../app/hiring.dart';
import '../../../app/router.dart';
import '../../../app/session.dart';
import '../../../app/work_providers.dart';
import '../../../core/icons.dart';
import '../../../core/tokens.dart';
import '../../../core/typography.dart';
import '../../../data/identity/api_error.dart';
import '../../../l10n/app_localizations.dart';
import '../../../widgets/fmw_button.dart';
import '../../../widgets/fmw_snackbar.dart';
import '../../../widgets/status_banner.dart';
import '../../work/work_common.dart';
import 'approval_text.dart';

const String _wasClosedFlag = 'hiring_was_closed';
const String _approvedSeenFlag = 'hiring_approved_seen';

/// "Call us": only when the team has a number in the config. The number is
/// handed to the dialler and is never written on the button or in its label.
class CallUsButton extends ConsumerStatefulWidget {
  const CallUsButton({super.key});

  @override
  ConsumerState<CallUsButton> createState() => _CallUsButtonState();
}

class _CallUsButtonState extends ConsumerState<CallUsButton> {
  bool _failed = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final phone = ref.watch(publicConfigProvider).value?.approval.teamPhone;
    if (phone == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: FmwSpacing.s2),
        FmwButton(
          label: l.approvalCallUs,
          icon: FmwIcons.phone,
          kind: FmwButtonKind.secondary,
          onPressed: () async {
            final opened = await ref.read(contactLauncherProvider).dial(phone);
            if (mounted) setState(() => _failed = !opened);
          },
        ),
        if (_failed) Semantics(liveRegion: true, child: Text(l.approvalCallFailed, style: FmwType.secondary)),
      ],
    );
  }
}

/// The approval status on My Posts (UX approval 3.2): an icon, a title and
/// sentences, never colour alone. It cannot be dismissed, except the one-time
/// "You are approved" card. Everything it shows follows `get_me`.
class HiringStatusCard extends ConsumerStatefulWidget {
  const HiringStatusCard({super.key});

  @override
  ConsumerState<HiringStatusCard> createState() => _HiringStatusCardState();
}

class _HiringStatusCardState extends ConsumerState<HiringStatusCard> {
  bool _approvedNews = false;
  bool _busy = false;
  String? _error;
  HiringGate? _checked;

  String get _user => ref.read(sessionProvider).me?.userId ?? '';

  /// Remembers that posting was off once, so approval is announced once.
  Future<void> _track(HiringGate gate) async {
    if (_checked == gate) return;
    _checked = gate;
    final flags = ref.read(seenFlagsProvider);
    final user = _user;
    if (gate != HiringGate.open) {
      await flags.mark(user, _wasClosedFlag);
      if (mounted && _approvedNews) setState(() => _approvedNews = false);
      return;
    }
    final news = await flags.seen(user, _wasClosedFlag) && !await flags.seen(user, _approvedSeenFlag);
    if (mounted && news) setState(() => _approvedNews = true);
  }

  Future<void> _closeNews() async {
    setState(() => _approvedNews = false);
    await ref.read(seenFlagsProvider).mark(_user, _approvedSeenFlag);
  }

  Future<void> _useOld() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final session = ref.read(sessionProvider.notifier);
    final api = ref.read(identityApiProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await api.withdrawEmployerChange();
      await session.refresh();
      final canPost = ref.read(sessionProvider).me?.employer?.approval?.canPost ?? false;
      showFmwSnackOn(messenger, canPost ? l.approvalUsedOld : l.approvalUsedOldPlain);
    } on ApiError catch (e) {
      if (mounted) {
        setState(() => _error = e.code == ApiErrorCode.network ? l.commonNoInternetKept : l.commonServerError);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final gate = ref.watch(hiringGateProvider);
    unawaited(_track(gate));
    if (gate == HiringGate.open) {
      if (!_approvedNews) return const SizedBox.shrink();
      final hasDraft = ref.watch(postDraftProvider.select((d) => d.isDirty));
      return _frame(FmwIcons.check, l.approvalApprovedTitle, [
        Text(l.approvalApprovedBody, style: FmwType.body),
        if (hasDraft) ...[
          const SizedBox(height: FmwSpacing.s3),
          FmwButton(
            label: l.approvalOpenDraft,
            onPressed: () {
              unawaited(_closeNews());
              context.go(Routes.post);
            },
          ),
        ],
        const SizedBox(height: FmwSpacing.s2),
        FmwButton(label: l.commonClose, kind: FmwButtonKind.text, onPressed: _closeNews),
      ]);
    }

    final approval = ref.watch(hiringApprovalProvider);
    if (approval == null) return const SizedBox.shrink();
    final config = ref.watch(publicConfigProvider).value?.approval;
    final canCall = config?.teamPhone != null;
    final household = ref.watch(sessionProvider.select((s) => s.me?.employer?.isHousehold ?? false));
    final own = ownPhoneText(ref.read(authRepositoryProvider).ownPhone);
    final now = ref.watch(clockProvider)();

    // Waiting and re-check: the call is the notice, so say where it stands.
    List<Widget> progress() {
      final due = approval.dueAt;
      final late = due != null && now.isAfter(due) && approval.callAttempts == 0;
      return [
        if (config != null) ...[
          const SizedBox(height: FmwSpacing.s2),
          Text(l.approvalHours(teamHoursText(l, config)), style: FmwType.secondary),
        ],
        if (approval.callAttempts > 0) ...[
          const SizedBox(height: FmwSpacing.s2),
          NoteRow(
            text: canCall ? '${l.approvalMissed} ${l.approvalMissedCall}' : l.approvalMissed,
            color: FmwColors.ink,
          ),
        ] else if (late) ...[
          const SizedBox(height: FmwSpacing.s2),
          NoteRow(text: l.approvalLate, color: FmwColors.ink),
        ],
        if (approval.callAttempts > 0 || late) const CallUsButton(),
      ];
    }

    final reason = rejectionReason(l, approval.reasonCode, household: household, canCall: canCall);
    final fix = <Widget>[
      if (approval.canResubmit) ...[
        const SizedBox(height: FmwSpacing.s3),
        FmwButton(label: l.approvalFix, onPressed: _busy ? null : () => context.push(Routes.hiringDetails)),
      ],
    ];

    return switch (gate) {
      HiringGate.waiting => _frame(FmwIcons.clock, l.approvalWaitingTitle, [
        Text(own == null ? l.approvalWaitingBodyNoPhone : l.approvalWaitingBody(own), style: FmwType.body),
        const SizedBox(height: FmwSpacing.s2),
        Text(l.approvalCardWaiting, style: FmwType.bodyStrong),
        const SizedBox(height: FmwSpacing.s1),
        Text(l.approvalWaitingAlertsLine, style: FmwType.secondary),
        ...progress(),
      ]),
      HiringGate.recheck => _frame(FmwIcons.clock, l.approvalRecheckTitle, [
        Text(own == null ? l.approvalRecheckBodyNoPhone : l.approvalRecheckBody(own), style: FmwType.body),
        const SizedBox(height: FmwSpacing.s2),
        Text(l.approvalOldShown, style: FmwType.bodyStrong),
        const SizedBox(height: FmwSpacing.s1),
        Text(l.approvalWaitingAlertsLine, style: FmwType.secondary),
        ...progress(),
      ]),
      HiringGate.rejected => _frame(
        FmwIcons.warning,
        approval.canResubmit ? l.approvalRejectedTitle : l.approvalRejectedFinalTitle,
        [Text(reason, style: FmwType.body), ...fix, const CallUsButton()],
      ),
      HiringGate.recheckRejected => _frame(FmwIcons.warning, l.approvalRecheckRejectedTitle, [
        Text(reason, style: FmwType.body),
        ...fix,
        const SizedBox(height: FmwSpacing.s2),
        if (_error != null) ...[StatusBanner(message: _error!), const SizedBox(height: FmwSpacing.s2)],
        FmwButton(label: l.approvalUseOld, kind: FmwButtonKind.secondary, loading: _busy, onPressed: _useOld),
        const CallUsButton(),
      ]),
      HiringGate.paused => _frame(FmwIcons.warning, l.hiringPausedTitle, [
        Text(l.hiringPausedBody, style: FmwType.body),
        const SizedBox(height: FmwSpacing.s2),
        Text(l.hiringPausedKept, style: FmwType.body),
        const CallUsButton(),
      ]),
      HiringGate.open => const SizedBox.shrink(),
    };
  }

  Widget _frame(IconData icon, String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: FmwSpacing.s3),
    child: Semantics(
      container: true,
      explicitChildNodes: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: FmwColors.card,
          borderRadius: BorderRadius.circular(FmwRadii.md),
          border: Border.all(color: FmwColors.edge, width: FmwBorders.control),
        ),
        child: Padding(
          padding: const EdgeInsets.all(FmwSpacing.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // A change of status is announced to a screen reader.
              Semantics(
                header: true,
                liveRegion: true,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, size: FmwSizes.icon, color: FmwColors.ink),
                    const SizedBox(width: FmwSpacing.s2),
                    Expanded(child: Text(title, style: FmwType.title3)),
                  ],
                ),
              ),
              const SizedBox(height: FmwSpacing.s2),
              ...children,
            ],
          ),
        ),
      ),
    ),
  );
}
