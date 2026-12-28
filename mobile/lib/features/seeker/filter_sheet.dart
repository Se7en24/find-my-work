import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/feed_providers.dart';
import '../../app/session.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/labels.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/employer/job_models.dart' show PayType;
import '../../data/feed/feed_models.dart';
import '../../data/identity/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_chip.dart';
import '../../widgets/fmw_sheet.dart';
import '../../widgets/skeleton.dart';

/// Where the sheet opens (the chips open it at their own group).
enum FilterGroup { day, work, pay, distance }

/// K04 Filter sheet (UX 2.18.3). Choices apply when "Show jobs" is tapped;
/// closing discards them.
Future<void> showFeedFilterSheet(BuildContext context, {FilterGroup focus = FilterGroup.day}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // The root navigator, so the sheet covers the tab bar.
    useRootNavigator: true,
    constraints: const BoxConstraints(maxWidth: FmwSizes.maxContentWidth),
    builder: (_) => FeedFilterSheet(focus: focus),
  );
}

class FeedFilterSheet extends ConsumerStatefulWidget {
  const FeedFilterSheet({super.key, this.focus = FilterGroup.day});

  final FilterGroup focus;

  @override
  ConsumerState<FeedFilterSheet> createState() => _FeedFilterSheetState();
}

class _FeedFilterSheetState extends ConsumerState<FeedFilterSheet> {
  late FeedFilters _draft = ref.read(feedFiltersProvider);
  final Map<FilterGroup, GlobalKey> _keys = {for (final g in FilterGroup.values) g: GlobalKey()};

  @override
  void initState() {
    super.initState();
    if (widget.focus != FilterGroup.day) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final c = _keys[widget.focus]?.currentContext;
        if (c != null && c.mounted) Scrollable.ensureVisible(c, duration: Duration.zero);
      });
    }
  }

  void _set(FeedFilters f) => setState(() => _draft = f);

  Future<void> _pickDate() async {
    final now = FmwFormat.ist(ref.read(clockProvider)());
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _draft.pickedDay ?? today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 60)),
    );
    if (picked != null && mounted) _set(_draft.copyWith(day: DayChoice.picked, pickedDay: picked));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cfg = ref.watch(feedConfigProvider);
    final place = ref.watch(seekerPlaceProvider);
    final categories = ref.watch(feedCategoriesProvider);
    final areas = ref.watch(areasProvider).value ?? const <Area>[];
    final areaName = areas.where((a) => a.id == place.areaId).map((a) => a.name).firstOrNull;
    final scaled = MediaQuery.textScalerOf(context).scale(16) > 20;

    Widget group(FilterGroup g, String title, String? semantics, List<Widget> children) => Padding(
      key: _keys[g],
      padding: const EdgeInsets.only(bottom: FmwSpacing.s6),
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: semantics,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(header: true, child: Text(title, style: FmwType.title3)),
            const SizedBox(height: FmwSpacing.s2),
            ...children,
          ],
        ),
      ),
    );

    Widget chips(List<Widget> items) => Wrap(spacing: FmwSpacing.s2, children: items);

    FmwFilterChip chip(String label, bool selected, VoidCallback onTap, {IconData? icon}) =>
        FmwFilterChip(label: label, selected: selected, icon: icon, onSelected: (_) => onTap());

    // Day
    final dayChips = chips([
      chip(l.filterDayAny, _draft.day == DayChoice.any, () => _set(_draft.copyWith(day: DayChoice.any))),
      chip(l.filterToday, _draft.day == DayChoice.today, () => _set(_draft.copyWith(day: DayChoice.today))),
      chip(l.filterTomorrow, _draft.day == DayChoice.tomorrow, () => _set(_draft.copyWith(day: DayChoice.tomorrow))),
      chip(l.filterNext7, _draft.day == DayChoice.next7, () => _set(_draft.copyWith(day: DayChoice.next7))),
      chip(
        _draft.day == DayChoice.picked && _draft.pickedDay != null
            ? FmwFormat.date(_draft.pickedDay!)
            : l.filterDayPick,
        _draft.day == DayChoice.picked,
        _pickDate,
        icon: FmwIcons.calendar,
      ),
    ]);

    // Type of work
    String nameFor(FeedCategory c) => c.labelEn.isNotEmpty ? c.labelEn : (skillLabel(l, c.slug) ?? c.slug);
    final cats = categories.when(
      data: (list) => list,
      loading: () => null,
      error: (_, _) => [for (final s in knownSkillSlugs) FeedCategory(slug: s, labelEn: '')],
    );
    final workChips = cats == null
        ? Semantics(
            label: l.filterCategoriesLoading,
            child: ExcludeSemantics(
              child: SkeletonScope(
                child: Wrap(
                  spacing: FmwSpacing.s2,
                  runSpacing: FmwSpacing.s2,
                  children: [for (var i = 0; i < 4; i++) const SkeletonBox(width: 96, height: FmwSizes.chipVisual)],
                ),
              ),
            ),
          )
        : chips([
            for (final c in cats)
              chip(nameFor(c), _draft.categories.contains(c.slug), () {
                final next = {..._draft.categories};
                if (!next.remove(c.slug)) next.add(c.slug);
                _set(_draft.copyWith(categories: next));
              }, icon: FmwIcons.forSlug(c.slug)),
          ]);

    // Pay
    String payName(PayType t) => switch (t) {
      PayType.perDay => l.filterPayDay,
      PayType.perHour => l.filterPayHour,
      PayType.fixed => l.filterPayJob,
    };
    final payChips = chips([
      chip(l.filterPayAny, _draft.payType == null, () => _set(_draft.copyWith(clearPay: true))),
      for (final t in PayType.values)
        chip(payName(t), _draft.payType == t, () {
          if (_draft.payType != t) _set(_draft.copyWith(payType: t, clearPayMin: true));
        }),
    ]);
    final payType = _draft.payType;

    // Distance
    final profileKm = place.radiusKm;
    final options = [...cfg.distanceOptionsKm];
    if (!options.contains(profileKm)) {
      options
        ..add(profileKm)
        ..sort();
    }
    final inForce = _draft.distanceKm ?? profileKm;
    final distChips = chips([
      for (final km in options)
        chip(
          km >= cfg.anywhereKm ? l.feedChipDistanceAny : l.filterDistChip(km),
          km == inForce,
          () => _set(km == profileKm ? _draft.copyWith(clearDistance: true) : _draft.copyWith(distanceKm: km)),
        ),
    ]);

    final apply = FmwButton(
      label: l.filterApply,
      onPressed: () {
        ref.read(feedFiltersProvider.notifier).set(_draft);
        Navigator.of(context).pop();
      },
    );
    final clear = FmwButton(
      label: l.filterClear,
      kind: FmwButtonKind.text,
      expand: scaled,
      onPressed: () => _set(FeedFilters.none),
    );

    return FmwSheetBody(
      title: l.filterTitle,
      onClose: () => Navigator.of(context).pop(),
      closeLabel: l.filterClose,
      actions: [
        if (scaled) ...[
          apply,
          clear,
        ] else
          Row(
            children: [
              clear,
              const SizedBox(width: FmwSpacing.s3),
              Expanded(child: apply),
            ],
          ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          group(FilterGroup.day, l.filterDayTitle, l.filterDayGroup, [
            dayChips,
            const SizedBox(height: FmwSpacing.s2),
            Text(l.filterDayNext7Helper, style: FmwType.secondary),
          ]),
          group(FilterGroup.work, l.filterWorkTitle, l.filterWorkGroup, [
            workChips,
            const SizedBox(height: FmwSpacing.s2),
            Text(l.filterWorkHelper, style: FmwType.secondary),
          ]),
          group(FilterGroup.pay, l.filterPayTitle, null, [
            payChips,
            if (payType != null) ...[
              const SizedBox(height: FmwSpacing.s2),
              Semantics(liveRegion: true, child: Text(l.filterPayMinTitle, style: FmwType.secondaryStrong)),
              chips([
                chip(l.filterPayMinAny, _draft.payMin == null, () => _set(_draft.copyWith(clearPayMin: true))),
                for (final amount in payMinOptions(cfg, payType))
                  chip(
                    l.filterPayMinChip(FmwFormat.number(amount)),
                    _draft.payMin == amount,
                    () => _set(_draft.copyWith(payMin: amount)),
                  ),
              ]),
            ],
            const SizedBox(height: FmwSpacing.s2),
            Text(l.filterPayHelper, style: FmwType.secondary),
          ]),
          group(FilterGroup.distance, l.filterDistTitle, null, [
            distChips,
            if (areaName != null) ...[
              const SizedBox(height: FmwSpacing.s2),
              Text(l.filterDistHelper(areaName), style: FmwType.secondary),
            ],
          ]),
        ],
      ),
    );
  }
}
