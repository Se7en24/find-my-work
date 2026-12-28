import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/feed_providers.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/session.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/labels.dart';
import '../../core/tokens.dart';
import '../../data/work/work_models.dart' show AppStatus;
import '../../widgets/fmw_ink_well.dart';
import '../reliability/reliability_parts.dart';
import '../safety/safety_menu.dart';
import '../../core/typography.dart';
import '../../data/feed/feed_models.dart';
import '../../data/identity/api_error.dart';
import '../../data/identity/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/job_card.dart';
import '../../widgets/job_text.dart';
import '../../widgets/money_text.dart';
import '../../widgets/skeleton.dart';
import '../../widgets/status_pill.dart';
import '../../widgets/when_text.dart';
import 'apply_bar.dart';
import 'feed/feed_parts.dart';
import 'job_place_map.dart';

/// K05 Job detail (UX 2.18.7, 2.19.2). Opens with the card's fields at once and
/// loads the rest from `get_job` under them. The sticky bar ([ApplyBar]) shows
/// the caller's own state with the job.
class JobDetailScreen extends ConsumerStatefulWidget {
  const JobDetailScreen({super.key, required this.jobId, this.card, this.tileProvider});

  final String jobId;

  /// The row the worker tapped, so the screen has content at once.
  final FeedJob? card;

  /// Tests inject a fake tile source.
  final TileProvider? tileProvider;

  @override
  ConsumerState<JobDetailScreen> createState() => _JobDetailScreenState();
}

class _JobDetailScreenState extends ConsumerState<JobDetailScreen> {
  Timer? _slowTimer;
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _slowTimer = Timer(feedSlowAfter, () {
      if (mounted) setState(() => _slow = true);
    });
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  void _retry() {
    setState(() => _slow = false);
    _slowTimer?.cancel();
    _slowTimer = Timer(feedSlowAfter, () {
      if (mounted) setState(() => _slow = true);
    });
    ref.invalidate(jobDetailProvider(widget.jobId));
  }

  void _back() => context.canPop() ? context.pop() : context.go(Routes.jobs);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final detail = ref.watch(jobDetailProvider(widget.jobId));
    final loaded = detail.value;
    final error = detail.hasError ? detail.error : null;
    final job = loaded?.job ?? widget.card;

    final unavailable = error is ApiError && error.code == ApiErrorCode.jobNotFound;
    return Scaffold(
      backgroundColor: FmwColors.paper,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: FmwSizes.maxContentWidth),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FmwTopBar.title(
                  title: '',
                  onBack: _back,
                  trailing: [
                    if (job != null)
                      JobSafetyMenu(
                        jobId: widget.jobId,
                        title: job.title,
                        employerName: job.employerLabel,
                        employerId: loaded?.employerId,
                        booking: loaded?.mine?.status == AppStatus.accepted ? WorkerBooking(applicationId: loaded!.mine!.id, startAt: job.startAt) : null,
                        onBlocked: _back,
                      ),
                  ],
                ),
                Expanded(
                  child: unavailable
                      ? StatusBlock(
                          icon: FmwIcons.info,
                          title: l.workerJobUnavailableTitle,
                          body: l.workerJobUnavailableBody,
                          actions: [FmwButton(label: l.workerJobBack, expand: false, onPressed: _back)],
                        )
                      : job == null
                      ? (error != null
                            ? StatusBlock(
                                icon: error is ApiError && error.code == ApiErrorCode.network
                                    ? FmwIcons.offline
                                    : FmwIcons.error,
                                title: l.workerJobLoadError,
                                body: '',
                                actions: [
                                  FmwButton(
                                    label: l.commonRetry,
                                    kind: FmwButtonKind.secondary,
                                    expand: false,
                                    onPressed: _retry,
                                  ),
                                ],
                              )
                            : const Padding(
                                padding: EdgeInsets.all(FmwSizes.screenMargin),
                                child: SkeletonScope(child: SkeletonJobCard()),
                              ))
                      : _Body(
                          job: job,
                          detail: loaded,
                          loadError: error,
                          slow: _slow && loaded == null && error == null,
                          onRetry: _retry,
                          tileProvider: widget.tileProvider,
                        ),
                ),
                if (!unavailable && job != null && (error == null || loaded != null)) ApplyBar(detail: loaded),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({
    required this.job,
    required this.detail,
    required this.loadError,
    required this.slow,
    required this.onRetry,
    this.tileProvider,
  });

  final FeedJob job;
  final JobDetail? detail;
  final Object? loadError;
  final bool slow;
  final VoidCallback onRetry;
  final TileProvider? tileProvider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final start = FmwFormat.ist(job.startAt);
    final end = FmwFormat.ist(job.endAt);
    final istNow = FmwFormat.ist(now);
    final soon = job.startingSoon(now);
    final endsNext = FmwFormat.dayKey(end) != FmwFormat.dayKey(start);
    final area = job.areaName;
    final type = EmployerType.parse(detail?.businessType);
    final isHousehold = type == EmployerType.household;
    final distance = job.distanceText(l);
    // Distances are measured from the middle of the WORKER's saved area.
    final place = ref.watch(seekerPlaceProvider);
    final areas = ref.watch(areasProvider).value ?? const <Area>[];
    final fromArea = areas.where((a) => a.id == place.areaId).map((a) => a.name).firstOrNull;

    Widget section(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(top: FmwSpacing.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(title, style: FmwType.title3)),
          const SizedBox(height: FmwSpacing.s2),
          ...children,
        ],
      ),
    );

    Widget lock(String text) => Padding(
      padding: const EdgeInsets.only(top: FmwSpacing.s2),
      child: Semantics(
        label: l.workerJobLockedSpoken(text),
        excludeSemantics: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(FmwIcons.lock, size: 16, color: FmwColors.muted),
            const SizedBox(width: FmwSpacing.s2),
            Expanded(child: Text(text, style: FmwType.secondary)),
          ],
        ),
      ),
    );

    Widget employerLine() => Wrap(
      spacing: FmwSpacing.s3,
      runSpacing: FmwSpacing.s1,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(job.labelOrFallback(l), style: FmwType.bodyStrong),
        if (job.rating != null)
          RatingText(rating: job.rating!, count: job.ratingCount)
        else
          StatusPill(status: PillStatus.fresh, label: l.statusNew),
        // The band word only, never a count, a date or a job (UX 2.20.10).
        if (detail?.employerCancelsLate == true)
          Semantics(
            button: true,
            label: '${l.pillCancelsLate}. ${l.cancelsLateOpen}',
            excludeSemantics: true,
            onTap: () => showCancelsLateSheet(context, detail?.lateReason),
            child: FmwInkWell(
              onTap: () => showCancelsLateSheet(context, detail?.lateReason),
              radius: FmwRadii.pill,
              builder: (context, _) => ConstrainedBox(
                constraints: const BoxConstraints(minHeight: FmwSizes.tapTarget),
                child: Center(child: StatusPill(status: PillStatus.lowReliability, label: l.pillCancelsLate)),
              ),
            ),
          ),
      ],
    );

    final d = detail;
    final hasPoint = d != null && d.lat != null && d.lng != null;
    final approxLabel = area != null ? l.workerJobPlaceApproxSpoken(area) : l.workerJobPlaceApproxBody;
    final exactLabel = area != null ? l.workerJobPlaceExactSpoken(area) : l.workerJobPlaceExactSpoken('');

    final placeChildren = <Widget>[
      if (hasPoint)
        JobPlaceMap(
          lat: d.lat!,
          lng: d.lng!,
          exposure: job.exposure,
          radiusM: job.publicRadiusM,
          spokenLabel: job.isApproximate ? approxLabel : exactLabel,
          tileProvider: tileProvider,
        )
      else if (d == null && loadError == null)
        const SkeletonScope(child: SkeletonBox(height: jobMapHeight)),
      const SizedBox(height: FmwSpacing.s2),
      if (job.isApproximate) ...[
        if (area != null) Text(l.workerJobPlaceApprox(area), style: FmwType.bodyStrong),
        Text(l.workerJobPlaceApproxBody, style: FmwType.body),
        if (distance != null) Text(l.workerJobPlaceExactDistance(distance), style: FmwType.body),
        if (fromArea != null) Text(l.workerJobDistanceFrom(fromArea), style: FmwType.secondary),
        lock(l.workerJobLockApprox),
        Padding(
          padding: const EdgeInsets.only(top: FmwSpacing.s1),
          child: Text(l.workerJobLockApproxWhy, style: FmwType.secondary),
        ),
      ] else ...[
        if (area != null) Text(l.workerJobPlaceExact(area), style: FmwType.bodyStrong),
        if (distance != null) Text(l.workerJobPlaceExactDistance(distance), style: FmwType.body),
        if (job.distanceM != null && job.distanceM! < 1000) Text(l.workerJobWalk, style: FmwType.body),
        if (fromArea != null) Text(l.workerJobDistanceFrom(fromArea), style: FmwType.secondary),
        lock(l.workerJobLockExact),
      ],
    ];

    // The part that needs `get_job`: skeleton, offline line, or the content.
    final List<Widget> rest;
    if (d == null) {
      rest = [
        if (loadError != null)
          Padding(
            padding: const EdgeInsets.only(top: FmwSpacing.s6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    loadError is ApiError && (loadError! as ApiError).code == ApiErrorCode.network
                        ? l.workerJobOffline
                        : l.workerJobLoadError,
                    style: FmwType.body,
                  ),
                ),
                FmwButton(label: l.commonRetry, kind: FmwButtonKind.secondary, expand: false, onPressed: onRetry),
              ],
            ),
          )
        else ...[
          const Padding(
            padding: EdgeInsets.only(top: FmwSpacing.s6),
            child: SkeletonScope(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SkeletonBox(height: 16, widthFactor: 0.5),
                  SizedBox(height: FmwSpacing.s2),
                  SkeletonBox(height: 14, widthFactor: 0.9),
                  SizedBox(height: FmwSpacing.s2),
                  SkeletonBox(height: 14, widthFactor: 0.7),
                ],
              ),
            ),
          ),
          if (slow) ...[
            const SizedBox(height: FmwSpacing.s2),
            Semantics(liveRegion: true, child: Text(l.commonSlow, style: FmwType.secondary)),
            FmwButton(label: l.commonRetry, kind: FmwButtonKind.secondary, expand: false, onPressed: onRetry),
          ],
        ],
      ];
    } else {
      final items = d.requirementItems;
      rest = [
        section(l.workerJobPlacesTitle, [
          Text(l.workerJobPlaces(d.neededCount, job.spotsLeft), style: FmwType.body),
          if (d.backupCount > 0) Text(l.workerJobBackups(job.backupSpotsLeft), style: FmwType.body),
          if (job.isStandby)
            Padding(
              padding: const EdgeInsets.only(top: FmwSpacing.s2),
              child: Text(l.workerJobStandby, style: FmwType.body),
            ),
        ]),
        if (items.isNotEmpty)
          section(l.workerJobGoodToKnow, [
            Semantics(
              container: true,
              label: l.workerJobGoodToKnowSpoken(items.length),
              child: Wrap(
                spacing: FmwSpacing.s2,
                runSpacing: FmwSpacing.s2,
                children: [for (final r in items) _ReadOnlyChip(text: r)],
              ),
            ),
          ]),
        if (d.description.trim().isNotEmpty)
          section(l.workerJobAbout, [Text(d.description.trim(), style: FmwType.body)]),
        section(l.workerJobEmployer, [
          employerLine(),
          if (job.rating == null) Text(l.workerJobNoRatings, style: FmwType.secondary),
          if (type != null && !isHousehold)
            Padding(
              padding: const EdgeInsets.only(top: FmwSpacing.s1),
              child: Text(type.label(l), style: FmwType.secondary),
            ),
          lock(l.workerJobPhoneLocked),
          const SizedBox(height: FmwSpacing.s3),
          Text(l.workerJobPayNote, style: FmwType.secondary),
        ]),
      ];
    }

    final typeLine = type != null && !isHousehold ? type.label(l) : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(FmwIcons.forSlug(job.categorySlug), size: FmwSizes.iconCard, color: FmwColors.ink),
              const SizedBox(width: FmwSpacing.s3),
              Expanded(
                child: Semantics(header: true, child: Text(job.title, style: FmwType.title1)),
              ),
            ],
          ),
          const SizedBox(height: FmwSpacing.s2),
          employerLine(),
          if (typeLine != null) Text(typeLine, style: FmwType.secondary),
          const SizedBox(height: FmwSpacing.s4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: MoneyText(
              amount: job.payInr,
              period: job.payType.word(l),
              semanticPeriod: job.payType.spoken(l),
              style: FmwType.displayPay,
            ),
          ),
          if (soon) ...[const SizedBox(height: FmwSpacing.s2), StartingSoonChip(label: l.jobStartingSoon)],
          const SizedBox(height: FmwSpacing.s2),
          WhenText(start: start, end: end, now: istNow),
          const SizedBox(height: FmwSpacing.s1),
          Text(l.workerJobDuration(job.durationHours), style: FmwType.secondary),
          if (endsNext) Text(l.workerJobEndsNext(FmwFormat.time(end)), style: FmwType.secondary),
          const Padding(
            padding: EdgeInsets.only(top: FmwSpacing.s4),
            child: Divider(height: 1, color: FmwColors.hairline),
          ),
          section(l.workerJobPlaceTitle, placeChildren),
          ...rest,
        ],
      ),
    );
  }
}

class _ReadOnlyChip extends StatelessWidget {
  const _ReadOnlyChip({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: FmwColors.sage, borderRadius: BorderRadius.circular(FmwRadii.sm)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: FmwSpacing.s3, vertical: FmwSpacing.s1),
        child: Text(text, style: FmwType.secondaryStrong),
      ),
    );
  }
}
