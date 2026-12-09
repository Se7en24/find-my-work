import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/work_providers.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/api_error.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_banner.dart';
import '../../widgets/status_pill.dart';
import '../../widgets/visible_refresh.dart';
import '../seeker/feed/feed_parts.dart' show StatusBlock;
import '../work/contact_buttons.dart';
import '../work/work_common.dart';

/// E15 Pay your workers (UX 2.20.7). Everything shown is what `my_compensation`
/// says: the amount, the word of each record, the dates and whether contact is
/// open. Nothing here is kept on the phone and no number is on the screen.
/// [topLine] is the sentence after a cancel ("Job cancelled. You owe Rs 600.").
class OwedScreen extends ConsumerWidget {
  const OwedScreen({super.key, this.topLine});
  final String? topLine;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(compensationProvider);
    final controller = ref.read(compensationProvider.notifier);
    void back() => context.canPop() ? context.pop() : context.go(Routes.posts);

    Widget body;
    final owed = s.employer;
    if (owed == null && s.phase == LoadPhase.loading) {
      body = const Padding(
        padding: EdgeInsets.all(FmwSizes.screenMargin),
        child: SkeletonScope(
          child: Column(
            children: [
              SkeletonJobCard(),
              SizedBox(height: FmwSpacing.s3),
              SkeletonJobCard(),
              SizedBox(height: FmwSpacing.s3),
              SkeletonJobCard(),
            ],
          ),
        ),
      );
    } else if (owed == null) {
      body = Center(
        child: SingleChildScrollView(
          child: StatusBlock(
            icon: s.offline ? FmwIcons.offline : FmwIcons.error,
            title: s.offline ? l.compOffline : l.compLoadError,
            body: '',
            actions: [
              FmwButton(
                label: l.commonRetry,
                kind: FmwButtonKind.secondary,
                expand: false,
                onPressed: () => controller.refresh(own: true),
              ),
            ],
          ),
        ),
      );
    } else {
      body = _loaded(context, ref, l, s, owed);
    }

    return Scaffold(
      backgroundColor: FmwColors.paper,
      body: ScreenFrame(
        topBar: FmwTopBar.title(title: l.compEmployerTitle, onBack: back),
        child: VisibleRefresh(
          onRefresh: () => controller.refresh(),
          isOffline: () => ref.read(compensationProvider).offline,
          child: body,
        ),
      ),
    );
  }

  Widget _loaded(BuildContext context, WidgetRef ref, AppLocalizations l, CompensationState s, EmployerOwed owed) {
    final open = owed.open;
    final total = open.fold(0, (a, i) => a + (i.amountInr ?? 0));
    // Rows grouped by job, newest job first, in the order the server sent them.
    final groups = <String, List<EmployerOwedItem>>{};
    for (final i in owed.items) {
      groups.putIfAbsent(i.jobId, () => []).add(i);
    }
    return RefreshIndicator(
      onRefresh: () => ref.read(compensationProvider.notifier).refresh(own: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s8),
        children: [
          if (topLine != null) ...[
            StatusBanner(message: topLine!, kind: StatusBannerKind.info),
            const SizedBox(height: FmwSpacing.s3),
          ],
          if (s.offline || s.error != null) ...[
            StatusBanner(message: s.offline ? l.compOffline : l.compLoadError),
            const SizedBox(height: FmwSpacing.s3),
          ],
          if (total > 0) ...[
            Semantics(header: true, child: Text(l.compEmployerTotal(total), style: FmwType.title2)),
            const SizedBox(height: FmwSpacing.s2),
            Text(l.compEmployerNote, style: FmwType.body),
            if (owed.postingBlocked)
              Padding(
                padding: const EdgeInsets.only(top: FmwSpacing.s1),
                child: Text(l.compPostingPaused, style: FmwType.bodyStrong),
              ),
          ] else if (owed.items.isEmpty)
            SizedBox(
              height: 300,
              child: EmptyState(title: l.compEmptyTitle, body: l.compEmptyBody, showShape: false),
            )
          else
            Semantics(header: true, child: Text(l.compEmptyTitle, style: FmwType.title2)),
          if (owed.cancelsLate)
            Padding(
              padding: const EdgeInsets.only(top: FmwSpacing.s2),
              child: Text(l.compRecordLine, style: FmwType.secondary),
            ),
          for (final g in groups.values) ...[
            const SizedBox(height: FmwSpacing.s5),
            Semantics(
              header: true,
              child: Text(
                l.compRowJob(g.first.jobTitle, g.first.jobStartAt == null ? '' : whenShort(g.first.jobStartAt!)),
                style: FmwType.title3,
              ),
            ),
            const SizedBox(height: FmwSpacing.s2),
            for (final i in g) ...[_Row(item: i), const SizedBox(height: FmwSpacing.s3)],
          ],
        ],
      ),
    );
  }
}

/// One record of E15. One group for a screen reader: name, status word, the
/// amount in rupees, the sentences, then its own buttons.
class _Row extends ConsumerWidget {
  const _Row({required this.item});
  final EmployerOwedItem item;

  Future<void> _paid(BuildContext context) async {
    await showWorkSheet<bool>(context, builder: (_) => _PaidSheet(item: item));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final first = item.firstName;
    final amount = item.amountInr ?? 0;
    final pill = switch (item.state) {
      CompState.owed => StatusPill(status: PillStatus.owed, label: l.statusOwed(amount)),
      CompState.employerSaysPaid => StatusPill(status: PillStatus.pending, label: l.statusPending),
      CompState.received ||
      CompState.closedAutomatically => StatusPill(status: PillStatus.received, label: l.statusReceived),
      CompState.underReview => null,
    };
    final auto = item.autoSettlesAt;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: FmwColors.card,
          borderRadius: BorderRadius.circular(FmwRadii.md),
          border: Border.all(color: FmwColors.hairline),
        ),
        child: Padding(
          padding: const EdgeInsets.all(FmwSpacing.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: FmwSpacing.s3,
                runSpacing: FmwSpacing.s1,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(item.workerName, style: FmwType.title3),
                  ?pill,
                  if (item.state == CompState.underReview)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(FmwIcons.info, size: 16, color: FmwColors.info),
                        const SizedBox(width: FmwSpacing.s1),
                        Text(l.compStatusReview, style: FmwType.secondaryStrong.copyWith(color: FmwColors.info)),
                      ],
                    ),
                ],
              ),
              if (item.state == CompState.underReview) ...[
                const SizedBox(height: FmwSpacing.s2),
                Text(l.compReview, style: FmwType.body),
              ],
              if (item.state.isOpen) ...[
                if (item.state == CompState.employerSaysPaid) ...[
                  const SizedBox(height: FmwSpacing.s2),
                  Text(l.compWaitingWorker(first), style: FmwType.bodyStrong),
                ],
                ..._contact(l, ref),
                if (auto != null) ...[
                  const SizedBox(height: FmwSpacing.s2),
                  Text(l.compAutoNote(first, whenDated(auto)), style: FmwType.secondary),
                ],
                if (item.state == CompState.owed && item.canMarkPaid) ...[
                  const SizedBox(height: FmwSpacing.s3),
                  FmwButton(label: l.compIPaid, onPressed: () => _paid(context)),
                ],
              ],
              if (item.state == CompState.closedAutomatically &&
                  (item.settledAt ?? auto ?? item.createdAt) != null) ...[
                const SizedBox(height: FmwSpacing.s2),
                Text(
                  l.compAutoClosed(whenDated((item.settledAt ?? auto ?? item.createdAt)!)),
                  style: FmwType.secondary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _contact(AppLocalizations l, WidgetRef ref) {
    switch (item.contactState) {
      case ContactState.available:
        return [
          const SizedBox(height: FmwSpacing.s3),
          ContactButtons(
            applicationId: item.applicationId,
            name: item.firstName,
            until: item.contactUntil,
            dated: true,
            onDenied: () => ref.read(compensationProvider.notifier).refresh(own: true),
          ),
        ];
      case ContactState.waitingWorker:
        return [
          const SizedBox(height: FmwSpacing.s2),
          NoteRow(text: l.compNumberLocked(item.firstName), icon: FmwIcons.lock, color: FmwColors.info),
        ];
      case ContactState.expired:
        return [const SizedBox(height: FmwSpacing.s2), Text(l.compContactClosed, style: FmwType.secondary)];
      case ContactState.none:
        return const [];
    }
  }
}

/// "Did you pay Arun K. Rs 200?" We do not check payments.
class _PaidSheet extends ConsumerStatefulWidget {
  const _PaidSheet({required this.item});
  final EmployerOwedItem item;

  @override
  ConsumerState<_PaidSheet> createState() => _PaidSheetState();
}

class _PaidSheetState extends ConsumerState<_PaidSheet> {
  bool _busy = false;
  String? _error;

  Future<void> _yes() async {
    final l = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    final e = await ref.read(compensationProvider.notifier).markPaid(widget.item.recordId);
    if (!mounted) return;
    if (e == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = switch (e.code) {
        ApiErrorCode.network => l.compErrOffline,
        ApiErrorCode.invalidState || ApiErrorCode.notFound => l.compErrState,
        _ => l.commonServerError,
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final item = widget.item;
    return PopScope(
      canPop: !_busy,
      child: FmwSheetBody(
        title: l.compIPaidTitle(item.workerName, item.amountInr ?? 0),
        actions: [
          if (_error != null) StatusBanner(message: _error!),
          FmwButton(label: l.compIPaidYes, loading: _busy, onPressed: _yes),
          FmwButton(
            label: l.compIPaidNo,
            kind: FmwButtonKind.secondary,
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          ),
        ],
        child: Text(l.compIPaidBody(item.firstName), style: FmwType.body),
      ),
    );
  }
}
