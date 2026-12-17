import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/alerts_providers.dart';
import '../../app/employer_providers.dart';
import '../../app/providers.dart';
import '../../app/session.dart';
import '../../app/work_providers.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/mode.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/alerts/alert_models.dart';
import '../../data/identity/api_error.dart';
import '../../data/identity/models.dart' show AppModeWire;

import '../../l10n/app_localizations.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_ink_well.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/visible_refresh.dart';
import '../seeker/feed/feed_parts.dart' show StatusBlock;
import '../work/work_common.dart';
import 'alert_nav.dart';
import 'alert_text.dart';

/// S09 Alerts for both spaces (UX section 1): day groups, unread dot plus the
/// word "New", Mark all read, delete, paging, empty and error states. One list
/// widget; the worker and employer colourways come from the theme (D18, D19).
class AlertsView extends ConsumerStatefulWidget {
  const AlertsView({super.key, required this.emptyBody});

  /// The empty-state line of this space.
  final String emptyBody;

  @override
  ConsumerState<AlertsView> createState() => _AlertsViewState();
}

class _AlertsViewState extends ConsumerState<AlertsView> {
  Future<void> _refresh() async {
    final mode = ref.read(modeProvider);
    if (mode == AppMode.seeker) ref.invalidate(rescueProvider);
    await Future.wait([
      ref.read(alertsProvider.notifier).refresh(),
      ref.read(pushProvider.notifier).refreshPermission(),
      if (mode == AppMode.seeker) ref.read(myJobsProvider.notifier).refresh(own: true) else ref.read(myPostsProvider.notifier).refresh(),
    ]);
  }

  Future<void> _delete(AlertEntry item) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final yes = await showWorkSheet<bool>(
      context,
      builder: (_) => Builder(
        builder: (ctx) => FmwSheetBody(
          title: l.alertsDeleteTitle,
          actions: [
            FmwButton(label: l.alertsDeleteConfirm, serious: true, onPressed: () => Navigator.of(ctx).pop(true)),
            FmwButton(label: l.alertsDeleteKeep, kind: FmwButtonKind.secondary, onPressed: () => Navigator.of(ctx).pop(false)),
          ],
          child: Text(l.alertsDeleteBody, style: FmwType.body),
        ),
      ),
    );
    if (yes != true) return;
    final ok = await ref.read(alertsProvider.notifier).delete(item.id);
    showFmwSnackOn(messenger, ok ? l.alertsDeleted : l.alertsDeleteFailed);
  }

  /// The server's read-time title, start and amount first; the loaded lists only fill what it left out.
  AlertInfo _info(AlertEntry a) {
    final lists = _listInfo(a);
    return AlertInfo(
      job: a.jobTitle ?? lists.job,
      start: a.startAt ?? lists.start,
      place: lists.place,
      amount: a.amountInr ?? lists.amount,
      canConfirm: lists.canConfirm,
    );
  }

  AlertInfo _listInfo(AlertEntry a) {
    if (a.space == AlertSpace.employer) {
      final p = ref.watch(myPostsProvider).posts?.where((p) => p.id == a.jobId).firstOrNull;
      return p == null ? AlertInfo.none : AlertInfo(job: p.title, start: p.startAt);
    }
    final jobs = ref.watch(myJobsProvider);
    final owed = ref.watch(compensationProvider).worker.items;
    final rec = a.recordId == null ? null : owed.where((o) => o.recordId == a.recordId).firstOrNull;
    final app = (a.applicationId == null ? null : jobs.byId(a.applicationId!)) ??
        (a.jobId == null ? null : jobs.items.where((i) => i.jobId == a.jobId).firstOrNull) ??
        (rec == null ? null : jobs.byId(rec.applicationId));
    if (app != null) {
      return AlertInfo(
        job: app.title,
        start: app.startAt,
        place: app.employerName.isEmpty ? null : app.employerName,
        amount: rec?.amountInr ?? app.compensationInr,
        canConfirm: app.canConfirm,
      );
    }
    if (rec != null) {
      return AlertInfo(job: rec.jobTitle, start: rec.jobStartAt, place: rec.employerName.isEmpty ? null : rec.employerName, amount: rec.amountInr);
    }
    return AlertInfo.none;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(alertsProvider);
    final push = ref.watch(pushProvider);
    final mode = ref.watch(modeProvider);
    final unread = ref.watch(unreadProvider);
    final now = ref.watch(clockProvider)();
    final controller = ref.read(alertsProvider.notifier);
    final other = mode.other;
    final otherCount = unread.of(spaceOf(other));
    final hasOther = ref.watch(sessionProvider.select((x) => x.me?.hasSpace(other) ?? false));

    ref.listen<AlertsState>(alertsProvider, (prev, next) {
      if (prev != null && next.markedAllSerial != prev.markedAllSerial) showFmwSnack(context, l.alertsMarkedAllRead);
    });

    final banner = push.showBanner ? const AlertsOffBanner() : null;
    final head = <Widget>[
      ?banner,
      if (s.refreshFailed && s.phase == LoadPhase.ready)
        _Line(text: l.alertsRefreshFailed, icon: s.offline ? FmwIcons.offline : FmwIcons.warning),
      if (hasOther && otherCount > 0)
        _OtherSpaceLine(
          text: other == AppMode.employer ? l.alertsOtherHiring(otherCount) : l.alertsOtherFinding(otherCount),
          onTap: () => openOtherSpaceAlerts(context, ref),
        ),
    ];

    final Widget body;
    if (s.phase == LoadPhase.loading) {
      body = ListView(
        physics: const NeverScrollableScrollPhysics(),
        children: [
          ...head,
          const SkeletonScope(
            child: Padding(
              padding: EdgeInsets.all(FmwSizes.screenMargin),
              child: Column(children: [SkeletonBox(height: 72), SizedBox(height: 12), SkeletonBox(height: 72), SizedBox(height: 12), SkeletonBox(height: 72)]),
            ),
          ),
        ],
      );
    } else if (s.phase == LoadPhase.failed) {
      final offline = s.error?.code == ApiErrorCode.network;
      body = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          ...head,
          SizedBox(
            height: 420,
            child: StatusBlock(
              icon: offline ? FmwIcons.offline : FmwIcons.error,
              title: l.alertsErrorTitle,
              body: l.alertsErrorBody,
              actions: [FmwButton(label: l.commonRetry, kind: FmwButtonKind.secondary, expand: false, onPressed: controller.refresh)],
            ),
          ),
        ],
      );
    } else if (s.items.isEmpty) {
      body = LayoutBuilder(
        builder: (context, box) => ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            ...head,
            SizedBox(
              height: box.maxHeight > 360 ? box.maxHeight - 120 : 360,
              child: EmptyState(title: l.alertsEmptyTitle, body: widget.emptyBody),
            ),
          ],
        ),
      );
    } else {
      body = _list(l, s, head, now, controller);
    }

    final announce = s.announce;
    return ScreenFrame(
      topBar: FmwTopBar.title(title: l.navAlerts),
      child: VisibleRefresh(
        onRefresh: _refresh,
        isOffline: () => ref.read(alertsProvider).offline,
        child: Stack(
          children: [
            RefreshIndicator(onRefresh: _refresh, child: body),
            if (announce != null)
              Positioned(
                left: 0,
                top: 0,
                child: Semantics(
                  liveRegion: true,
                  label: l.alertsNewAnnounce(composeAlert(l, announce, _info(announce), now: now).title),
                  child: const SizedBox(width: 1, height: 1),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _list(AppLocalizations l, AlertsState s, List<Widget> head, DateTime now, AlertsController controller) {
    final today = FmwFormat.ist(now);
    String dayLabel(DateTime t) {
      final d = FmwFormat.ist(t);
      final diff = DateTime(today.year, today.month, today.day).difference(DateTime(d.year, d.month, d.day)).inDays;
      if (diff == 0) return l.alertsDayToday;
      if (diff == 1) return l.alertsDayYesterday;
      return FmwFormat.date(d);
    }

    final rows = <Widget>[...head];
    if (s.unread > 0) {
      rows.add(
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.only(right: FmwSpacing.s2),
            child: FmwButton(label: l.alertsMarkAllRead, kind: FmwButtonKind.text, expand: false, onPressed: controller.markAllRead),
          ),
        ),
      );
    }
    String? lastDay;
    for (final a in s.items) {
      final d = dayLabel(a.createdAt);
      if (d != lastDay) {
        rows.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s3, FmwSizes.screenMargin, FmwSpacing.s1),
            child: Semantics(header: true, child: Text(d, style: FmwType.title3)),
          ),
        );
        lastDay = d;
      }
      final info = _info(a);
      rows.add(
        AlertTile(
          key: ValueKey(a.id),
          item: a,
          text: composeAlert(l, a, info, now: now),
          age: _age(l, now, a.createdAt),
          onTap: () => openAlert(context, ref, a),
          onMarkRead: () => controller.markRead(a.id),
          onDelete: () => _delete(a),
        ),
      );
    }
    if (s.loadingMore) {
      rows.add(const Padding(padding: EdgeInsets.all(FmwSpacing.s4), child: SkeletonScope(child: SkeletonBox(height: 72))));
    } else if (s.moreFailed) {
      rows.add(
        Padding(
          padding: const EdgeInsets.all(FmwSizes.screenMargin),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(liveRegion: true, child: Text(l.alertsLoadMoreFailed, style: FmwType.body)),
              FmwButton(label: l.commonRetry, kind: FmwButtonKind.secondary, expand: false, onPressed: controller.loadMore),
            ],
          ),
        ),
      );
    } else if (!s.hasMore) {
      rows.add(
        Padding(
          padding: const EdgeInsets.all(FmwSizes.screenMargin),
          child: Text(l.alertsFooter, textAlign: TextAlign.center, style: FmwType.secondary),
        ),
      );
    }
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: rows.length,
      itemBuilder: (context, i) {
        if (s.hasMore && i >= rows.length - 4) WidgetsBinding.instance.addPostFrameCallback((_) => controller.loadMore());
        return rows[i];
      },
    );
  }

  /// "2 hours ago" on the day itself, the clock time on an earlier day (the day header says which).
  String _age(AppLocalizations l, DateTime now, DateTime at) {
    final a = FmwFormat.ist(at);
    final n = FmwFormat.ist(now);
    final same = a.year == n.year && a.month == n.month && a.day == n.day;
    return same ? agoText(l, now, at) : FmwFormat.time(a);
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.text, required this.icon});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, 0),
    child: Semantics(
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(child: Icon(icon, size: 18, color: FmwColors.ink2)),
          const SizedBox(width: FmwSpacing.s2),
          Expanded(child: Text(text, style: FmwType.secondary)),
        ],
      ),
    ),
  );
}

class _OtherSpaceLine extends StatelessWidget {
  const _OtherSpaceLine({required this.text, required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, 0),
    child: Align(
      alignment: Alignment.centerLeft,
      child: FmwButton(label: text, kind: FmwButtonKind.text, expand: false, onPressed: onTap),
    ),
  );
}

/// One alert. One tap target at least 64 dp tall; unread = a dot plus the word
/// "New" (never colour alone); the whole row is one node for a screen reader.
class AlertTile extends StatelessWidget {
  const AlertTile({
    super.key,
    required this.item,
    required this.text,
    required this.age,
    required this.onTap,
    required this.onMarkRead,
    required this.onDelete,
  });

  final AlertEntry item;
  final AlertText text;
  final String age;
  final VoidCallback onTap;
  final VoidCallback onMarkRead;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final m = context.fmw;
    final unread = item.unread;
    final spoken = [if (unread) l.alertsUnreadSpoken, text.title, text.body, age].join('. ');
    final titleStyle = unread ? FmwType.bodyStrong : FmwType.body;
    return Semantics(
      button: true,
      label: spoken,
      excludeSemantics: true,
      onTap: onTap,
      onLongPress: onDelete,
      customSemanticsActions: {
        if (unread) CustomSemanticsAction(label: l.alertsMarkReadAction): onMarkRead,
        CustomSemanticsAction(label: l.alertsDeleteAction): onDelete,
      },
      child: FmwInkWell(
        onTap: onTap,
        onLongPress: onDelete,
        overlay: FmwColors.pressOverlayOnLight,
        builder: (context, _) => ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: FmwSizes.screenMargin, vertical: FmwSpacing.s3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(color: m.accentTint, borderRadius: BorderRadius.circular(FmwRadii.md)),
                  child: SizedBox(width: 40, height: 40, child: Icon(text.icon, size: FmwSizes.icon, color: FmwColors.ink)),
                ),
                const SizedBox(width: FmwSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(text.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: titleStyle),
                      const SizedBox(height: 2),
                      Text(text.body, maxLines: 6, overflow: TextOverflow.ellipsis, style: FmwType.body.copyWith(color: FmwColors.ink2)),
                      const SizedBox(height: FmwSpacing.s1),
                      Wrap(
                        spacing: FmwSpacing.s3,
                        runSpacing: FmwSpacing.s1,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (unread) _NewTag(label: l.alertsNewWord),
                          Text(age, style: FmwType.secondary),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The dot and the word together: one thing, never colour alone.
class _NewTag extends StatelessWidget {
  const _NewTag({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      DecoratedBox(
        decoration: BoxDecoration(color: context.fmw.accentText, shape: BoxShape.circle),
        child: const SizedBox(width: 10, height: 10),
      ),
      const SizedBox(width: 6),
      Text(label, style: FmwType.secondaryStrong),
    ],
  );
}

/// "Alerts are off on this phone." (UX 2.4): calm, never blocking.
class AlertsOffBanner extends ConsumerWidget {
  const AlertsOffBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final big = MediaQuery.textScalerOf(context).scale(14) > 14 * 1.3;
    final cta = FmwButton(
      label: l.alertsOffBannerCta,
      kind: FmwButtonKind.secondary,
      expand: big,
      onPressed: () => ref.read(pushProvider.notifier).turnOn(),
    );
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(l.alertsOffBannerTitle, style: FmwType.bodyStrong)),
        const SizedBox(height: 2),
        Text(l.alertsOffBannerBody, style: FmwType.body),
      ],
    );
    final close = Semantics(
      button: true,
      label: l.alertsOffBannerClose,
      excludeSemantics: true,
      onTap: () => ref.read(pushProvider.notifier).hideBanner(),
      child: FmwInkWell(
        onTap: () => ref.read(pushProvider.notifier).hideBanner(),
        overlay: FmwColors.pressOverlayOnLight,
        builder: (context, _) => const SizedBox(
          width: FmwSizes.tapTarget,
          height: FmwSizes.tapTarget,
          child: Icon(FmwIcons.close, size: FmwSizes.icon, color: FmwColors.ink),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s2),
      child: DecoratedBox(
        decoration: BoxDecoration(color: FmwColors.infoTint, borderRadius: BorderRadius.circular(FmwRadii.md)),
        child: Padding(
          padding: const EdgeInsets.all(FmwSpacing.s3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!big) ...[const ExcludeSemantics(child: Icon(FmwIcons.info, size: FmwSizes.icon, color: FmwColors.info)), const SizedBox(width: FmwSpacing.s3)],
                  Expanded(
                    child: big
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [const ExcludeSemantics(child: Icon(FmwIcons.info, size: FmwSizes.icon, color: FmwColors.info)), const SizedBox(height: FmwSpacing.s1), text],
                          )
                        : text,
                  ),
                  close,
                ],
              ),
              const SizedBox(height: FmwSpacing.s2),
              big ? cta : Align(alignment: Alignment.centerLeft, child: cta),
            ],
          ),
        ),
      ),
    );
  }
}
