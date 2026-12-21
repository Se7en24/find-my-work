import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/alerts_providers.dart';
import '../../app/feed_providers.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/session.dart';
import '../../app/work_providers.dart';
import '../../core/app_config.dart';
import '../../core/icons.dart';
import '../../core/labels.dart';
import '../../core/mode.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/feed/feed_models.dart';
import '../../data/identity/api_error.dart';
import '../../data/identity/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/job_card.dart';
import '../../widgets/job_text.dart';
import '../../widgets/screen_frame.dart';
import '../alerts/rescue_strip.dart';
import '../reliability/reliability_banner.dart';
import '../reliability/reliability_parts.dart';
import 'feed/feed_parts.dart';
import 'filter_sheet.dart';

/// K02 nearby jobs feed (UX 2.18.2) on the real `nearby_jobs`. The list shows
/// the server order as it comes; nothing here sorts or filters on the phone.
class JobsScreen extends ConsumerStatefulWidget {
  const JobsScreen({super.key});

  @override
  ConsumerState<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends ConsumerState<JobsScreen> {
  /// The category slugs the sheet may offer, used to drop a hidden one.
  void _dropHiddenCategories(List<FeedCategory> list) {
    final filters = ref.read(feedFiltersProvider);
    if (filters.categories.isEmpty) return;
    final known = {for (final c in list) c.slug};
    final kept = filters.categories.where(known.contains).toSet();
    if (kept.length != filters.categories.length) {
      ref.read(feedFiltersProvider.notifier).set(filters.copyWith(categories: kept));
    }
  }

  Future<void> _changeArea() async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final area = await context.push<Area>(Routes.areaChange);
    if (area != null) showFmwSnackOn(messenger, l.areaChangeDone(area.name));
  }

  Future<void> _pullRefresh() {
    ref.invalidate(feedCategoriesProvider);
    ref.invalidate(rescueProvider);
    return ref.read(feedControllerProvider.notifier).refresh();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final clock = ref.watch(clockProvider);
    final state = ref.watch(feedControllerProvider);
    final filters = ref.watch(feedFiltersProvider);
    final cfg = ref.watch(feedConfigProvider);
    final place = ref.watch(seekerPlaceProvider);
    final areas = ref.watch(areasProvider).value ?? const <Area>[];
    final areaName = areas.where((a) => a.id == place.areaId).map((a) => a.name).firstOrNull;
    final categories = ref.watch(feedCategoriesProvider);
    final controller = ref.read(feedControllerProvider.notifier);

    ref.listen<AsyncValue<List<FeedCategory>>>(feedCategoriesProvider, (_, next) {
      final list = next.value;
      if (list != null) _dropHiddenCategories(list);
    });
    // Prime the config so the page size and thin-supply rule come from the server.
    ref.watch(publicConfigProvider);

    String nameOf(String slug) {
      final c = categories.value?.where((c) => c.slug == slug).firstOrNull;
      if (c != null && c.labelEn.isNotEmpty) return c.labelEn;
      return skillLabel(l, slug) ?? l.categoryOther;
    }

    final ready = state.phase == FeedPhase.ready;
    final announcement = ready && state.serial > 0
        ? (state.rows.isEmpty && state.farther.isEmpty
              ? l.feedResultsNone
              : state.hasMore
              ? l.feedResultsMore(state.rows.length)
              : l.feedResultsCount(state.rows.length + state.farther.length))
        : null;

    final header = SliverToBoxAdapter(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FmwSizes.screenMargin,
              FmwSpacing.s2,
              FmwSizes.screenMargin,
              FmwSpacing.s1,
            ),
            child: Semantics(header: true, child: Text(l.jobsHeader, style: FmwType.title1)),
          ),
          if (place.areaId != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: FmwSizes.screenMargin),
              child: _AreaRow(areaName: areaName, onChange: _changeArea),
            ),
          if (place.areaId != null)
            FeedChipRow(
              filters: filters,
              config: cfg,
              profileKm: place.radiusKm,
              nameOf: nameOf,
              onDay: (d) => ref.read(feedFiltersProvider.notifier).toggleDay(d),
              onOpen: (g) => showFeedFilterSheet(context, focus: g),
            ),
          if (announcement != null)
            Semantics(
              liveRegion: true,
              label: announcement,
              child: const SizedBox(width: double.infinity, height: 1),
            ),
          if (state.offline && state.savedAt != null)
            FeedBanner(message: l.feedOfflineCached(timeAgoText(l, clock(), state.savedAt!)))
          else if (state.refreshFailed)
            FeedBanner(
              message: l.feedRefreshFailed,
              kind: FeedBannerKind.warning,
              actionLabel: l.commonRetry,
              onAction: controller.refresh,
            ),
          if (state.backOnline) FeedBanner(message: l.commonBackOnline),
          const ReliabilityBanner(),
          const RescueStrip(),
          const SizedBox(height: FmwSpacing.s2),
        ],
      ),
    );

    final slivers = <Widget>[header, ..._body(context, l, state, filters, cfg, place, now, controller)];

    return ScreenFrame(
      topBar: FmwTopBar.home(
        mode: AppMode.seeker,
        area: AppConfig.area,
        onBellTap: () => context.go(Routes.alerts),
        bellCount: ref.watch(unreadProvider.select((u) => u.seeker)),
      ),
      child: Semantics(
        customSemanticsActions: {CustomSemanticsAction(label: l.feedRefreshAction): _pullRefresh},
        child: RefreshIndicator(
          onRefresh: _pullRefresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              ...slivers,
              const SliverToBoxAdapter(child: SizedBox(height: FmwSpacing.s6)),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body(
    BuildContext context,
    AppLocalizations l,
    FeedState state,
    FeedFilters filters,
    FeedConfig cfg,
    SeekerPlace place,
    DateTime now,
    FeedController controller,
  ) {
    switch (state.phase) {
      case FeedPhase.loading:
        return [
          SliverToBoxAdapter(
            child: FeedSkeleton(slow: state.slow, onRetry: controller.refresh),
          ),
        ];
      case FeedPhase.noArea:
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: StatusBlock(
              icon: FmwIcons.mapPin,
              title: l.feedNoAreaTitle,
              body: l.feedNoAreaBody,
              actions: [FmwButton(label: l.feedNoAreaCta, expand: false, onPressed: _changeArea)],
            ),
          ),
        ];
      case FeedPhase.needsSetup:
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: StatusBlock(
              icon: FmwIcons.userPlus,
              title: l.setupTitleFinding,
              body: l.setupIntro,
              actions: [
                FmwButton(label: l.setupStart, expand: false, onPressed: () => context.push(Routes.setupSeeker)),
              ],
            ),
          ),
        ];
      case FeedPhase.failed:
        final offline = state.error?.code == ApiErrorCode.network;
        return [
          SliverFillRemaining(
            hasScrollBody: false,
            child: StatusBlock(
              icon: offline ? FmwIcons.offline : FmwIcons.error,
              title: offline ? l.feedOfflineTitle : l.feedErrorTitle,
              body: offline ? l.feedOfflineBody : l.feedErrorBody,
              actions: [
                FmwButton(
                  label: l.commonRetry,
                  kind: FmwButtonKind.secondary,
                  expand: false,
                  onPressed: controller.refresh,
                ),
              ],
            ),
          ),
        ];
      case FeedPhase.ready:
        return _readyBody(context, l, state, filters, cfg, place, now, controller);
    }
  }

  List<Widget> _readyBody(
    BuildContext context,
    AppLocalizations l,
    FeedState state,
    FeedFilters filters,
    FeedConfig cfg,
    SeekerPlace place,
    DateTime now,
    FeedController controller,
  ) {
    final noRows = state.rows.isEmpty;
    final noFarther = state.farther.isEmpty;
    if (noRows && noFarther) return [_emptyState(context, l, filters, cfg, place, controller)];

    // Flat list of rows: headers, cards, footers. Built once per state.
    final items = <_Item>[];
    String? lastGroup;
    for (final job in state.rows) {
      // While the worker has the group hidden the server stops ranking it first, so nothing is regrouped here.
      final rescue = job.isRescue;
      final group = rescue ? 'rescue' : job.istDay;
      if (group != lastGroup) {
        items.add(rescue ? _Item.rescueHeader(l.feedRescueHeader, job.istDay) : _Item.header(job.dayLabel(now, l)));
        lastGroup = group;
      }
      items.add(_Item.job(job));
    }
    if (noRows) items.add(_Item.noneClose());
    if (!noFarther) {
      items.add(_Item.farther());
      for (final job in state.farther) {
        items.add(_Item.job(job));
      }
    }
    if (state.loadingMore) {
      items.add(_Item.loadingMore());
    } else if (state.moreFailed) {
      items.add(_Item.moreError());
    } else if (state.hasMore) {
      items.add(_Item.loadMore());
    } else if (state.complete) {
      items.add(_Item.end());
    }

    return [
      if (state.complete)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, 0, FmwSizes.screenMargin, FmwSpacing.s2),
            child: Text(l.feedCount(state.rows.length), style: FmwType.secondary),
          ),
        ),
      SliverList.builder(
        itemCount: items.length,
        itemBuilder: (context, i) {
          if (state.hasMore && i >= items.length - 5) {
            WidgetsBinding.instance.addPostFrameCallback((_) => controller.loadMore(auto: true));
          }
          return _itemWidget(context, l, items[i], now, controller);
        },
      ),
    ];
  }

  Widget _itemWidget(BuildContext context, AppLocalizations l, _Item item, DateTime now, FeedController controller) {
    const margin = EdgeInsets.symmetric(horizontal: FmwSizes.screenMargin);
    switch (item.kind) {
      case _Kind.header:
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            FmwSizes.screenMargin,
            FmwSpacing.s2,
            FmwSizes.screenMargin,
            FmwSpacing.s2,
          ),
          child: item.rescueDay == null
              ? Semantics(header: true, child: Text(item.text!, style: FmwType.title3))
              : Row(
                  children: [
                    Expanded(child: Semantics(header: true, child: Text(item.text!, style: FmwType.title3))),
                    FmwButton(
                      label: l.rescueStripHide,
                      kind: FmwButtonKind.text,
                      expand: false,
                      onPressed: () => hideRescue(context, ref),
                    ),
                  ],
                ),
        );
      case _Kind.job:
        return Padding(
          padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, 0, FmwSizes.screenMargin, FmwSpacing.s3),
          child: JobCard(
            job: item.job!,
            now: now,
            greyedReason: item.job!.blockedReason == null
                ? null
                : blockedLine(l, item.job!.blockedReason!, until: ref.watch(standingProvider).value?.pausedUntil),
            onTap: () => context.push(Routes.jobDetailPath(item.job!.id), extra: item.job),
          ),
        );
      case _Kind.noneClose:
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            FmwSizes.screenMargin,
            FmwSpacing.s2,
            FmwSizes.screenMargin,
            FmwSpacing.s2,
          ),
          child: Text(l.thinCloseTitle, style: FmwType.bodyStrong),
        );
      case _Kind.farther:
        return Padding(
          padding: const EdgeInsets.fromLTRB(
            FmwSizes.screenMargin,
            FmwSpacing.s4,
            FmwSizes.screenMargin,
            FmwSpacing.s2,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text(l.feedFartherTitle, style: FmwType.title3)),
              const SizedBox(height: FmwSpacing.s1),
              Text(l.feedFartherNote, style: FmwType.secondary),
            ],
          ),
        );
      case _Kind.loadingMore:
        return Padding(
          padding: margin.copyWith(top: FmwSpacing.s2),
          child: Semantics(
            liveRegion: true,
            label: l.feedLoadingMore,
            child: ExcludeSemantics(child: Text(l.feedLoadingMore, style: FmwType.secondary)),
          ),
        );
      case _Kind.moreError:
        return Padding(
          padding: margin,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(liveRegion: true, child: Text(l.feedMoreError, style: FmwType.body)),
              FmwButton(
                label: l.commonRetry,
                kind: FmwButtonKind.secondary,
                expand: false,
                onPressed: controller.loadMore,
              ),
            ],
          ),
        );
      case _Kind.loadMore:
        return Padding(
          padding: margin,
          child: FmwButton(
            label: l.feedLoadMoreButton,
            kind: FmwButtonKind.text,
            expand: false,
            onPressed: controller.loadMore,
          ),
        );
      case _Kind.end:
        return Padding(
          padding: margin.copyWith(top: FmwSpacing.s2),
          child: Text(l.feedEnd, textAlign: TextAlign.center, style: FmwType.secondary),
        );
    }
  }

  /// T1, T4 and T5 (UX 2.18.4): nothing was found at all.
  Widget _emptyState(
    BuildContext context,
    AppLocalizations l,
    FeedFilters filters,
    FeedConfig cfg,
    SeekerPlace place,
    FeedController controller,
  ) {
    final notifier = ref.read(feedFiltersProvider.notifier);
    final km = filters.distanceKm ?? place.radiusKm;
    final Widget child;
    if (filters.hasContentFilters) {
      // T5: filters hide everything.
      child = EmptyState(
        title: l.thinFilteredTitle,
        body: l.thinFilteredBody,
        actionLabel: l.thinFilteredClear,
        onAction: notifier.clear,
        secondaryLabel: filters.day == DayChoice.today ? l.thinFilteredWeek : null,
        onSecondary: filters.day == DayChoice.today ? () => notifier.set(filters.copyWith(day: DayChoice.next7)) : null,
      );
    } else if (filters.distanceKm != null && filters.distanceKm! < cfg.anywhereKm) {
      // T4: a chosen distance is respected, nothing shows automatically.
      child = EmptyState(
        title: l.thinRangeTitle(km),
        body: l.thinRangeBody,
        actionLabel: l.thinRangeCta,
        onAction: () => notifier.set(filters.copyWith(distanceKm: cfg.anywhereKm)),
      );
    } else {
      // T1: no jobs anywhere.
      child = EmptyState(
        title: l.thinNoneTitle,
        body: l.thinNoneBody,
        actionLabel: l.thinNoneRefresh,
        onAction: controller.refresh,
        secondaryLabel: l.feedAreaChange,
        onSecondary: _changeArea,
      );
    }
    return SliverFillRemaining(hasScrollBody: false, child: child);
  }
}

/// "Near {area}" with the Change area button. At large text the button drops
/// under the name so the name never breaks letter by letter.
class _AreaRow extends StatelessWidget {
  const _AreaRow({required this.areaName, required this.onChange});

  final String? areaName;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final big = MediaQuery.textScalerOf(context).scale(14) > 14 * 1.3;
    final name = areaName == null
        ? null
        : Row(
            children: [
              const ExcludeSemantics(child: Icon(FmwIcons.mapPin, size: 16, color: FmwColors.muted)),
              const SizedBox(width: FmwSpacing.s1),
              Flexible(child: Text(l.feedAreaNear(areaName!), style: FmwType.secondaryStrong)),
            ],
          );
    final button = FmwButton(label: l.feedAreaChange, kind: FmwButtonKind.text, expand: false, onPressed: onChange);
    if (big) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [?name, button]);
    }
    return Row(
      children: [
        if (name != null) Flexible(child: name),
        const Spacer(),
        button,
      ],
    );
  }
}

enum _Kind { header, job, noneClose, farther, loadingMore, moreError, loadMore, end }

class _Item {
  const _Item._(this.kind, {this.text, this.job, this.rescueDay});
  factory _Item.header(String t) => _Item._(_Kind.header, text: t);
  factory _Item.rescueHeader(String t, String day) => _Item._(_Kind.header, text: t, rescueDay: day);
  factory _Item.job(FeedJob j) => _Item._(_Kind.job, job: j);
  factory _Item.noneClose() => const _Item._(_Kind.noneClose);
  factory _Item.farther() => const _Item._(_Kind.farther);
  factory _Item.loadingMore() => const _Item._(_Kind.loadingMore);
  factory _Item.moreError() => const _Item._(_Kind.moreError);
  factory _Item.loadMore() => const _Item._(_Kind.loadMore);
  factory _Item.end() => const _Item._(_Kind.end);

  final _Kind kind;
  final String? text;
  final FeedJob? job;

  /// Set on the same-day group header: it carries the Hide button.
  final String? rescueDay;
}
