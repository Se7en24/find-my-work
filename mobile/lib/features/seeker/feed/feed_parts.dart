import 'package:flutter/material.dart';

import '../../../core/icons.dart';
import '../../../core/tokens.dart';
import '../../../core/typography.dart';
import '../../../data/feed/feed_models.dart';
import '../../../l10n/app_localizations.dart';
import '../../../widgets/fmw_button.dart';
import '../../../widgets/fmw_chip.dart';
import '../../../widgets/skeleton.dart';
import '../filter_sheet.dart';

/// "just now", "10 minutes ago", "3 hours ago" for the saved-list banner.
String timeAgoText(AppLocalizations l, DateTime now, DateTime then) {
  final m = now.difference(then).inMinutes;
  if (m < 1) return l.timeAgoJustNow;
  if (m < 60) return l.timeAgoMinutes(m);
  return l.timeAgoHours(m ~/ 60);
}

/// The "Work type" chip text: nothing, one name, or "{name} +{n}".
String workTypeChipLabel(AppLocalizations l, FeedFilters f, String Function(String slug) nameOf) {
  if (f.categories.isEmpty) return l.feedChipWorkType;
  final sorted = f.categories.toList()..sort();
  final first = nameOf(sorted.first);
  return sorted.length == 1 ? first : l.feedChipWorkTypeMany(first, sorted.length - 1);
}

/// One row of chips (UX 2.18.2): three day choices, then Work type, Within km
/// and Filters, which open the sheet at their group. It scrolls sideways.
class FeedChipRow extends StatelessWidget {
  const FeedChipRow({
    super.key,
    required this.filters,
    required this.config,
    required this.profileKm,
    required this.nameOf,
    required this.onDay,
    required this.onOpen,
  });

  final FeedFilters filters;
  final FeedConfig config;
  final int profileKm;
  final String Function(String slug) nameOf;
  final ValueChanged<DayChoice> onDay;
  final ValueChanged<FilterGroup> onOpen;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final km = filters.distanceKm ?? profileKm;
    final anywhere = km >= config.anywhereKm;
    final workLabel = workTypeChipLabel(l, filters, nameOf);
    final distLabel = anywhere ? l.feedChipDistanceAny : l.feedChipDistance(km);
    final n = filters.groupCount;
    final filtersLabel = n == 0 ? l.feedChipFiltersNone : l.feedChipFilters(n);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: FmwSizes.screenMargin),
      child: Row(
        children: [
          FmwFilterChip(
            label: l.filterToday,
            selected: filters.day == DayChoice.today,
            onSelected: (_) => onDay(DayChoice.today),
          ),
          const SizedBox(width: FmwSpacing.s2),
          FmwFilterChip(
            label: l.filterTomorrow,
            selected: filters.day == DayChoice.tomorrow,
            onSelected: (_) => onDay(DayChoice.tomorrow),
          ),
          const SizedBox(width: FmwSpacing.s2),
          FmwFilterChip(
            label: l.filterNext7,
            selected: filters.day == DayChoice.next7,
            onSelected: (_) => onDay(DayChoice.next7),
          ),
          const SizedBox(width: FmwSpacing.s2),
          FmwFilterChip(
            label: workLabel,
            selected: filters.categories.isNotEmpty,
            semanticLabel: filters.categories.isEmpty ? l.feedChipNoneChosen(l.feedChipWorkType) : workLabel,
            semanticHint: l.feedChipOpensHint,
            onSelected: (_) => onOpen(FilterGroup.work),
          ),
          const SizedBox(width: FmwSpacing.s2),
          FmwFilterChip(
            label: distLabel,
            selected: filters.distanceKm != null,
            semanticHint: l.feedChipOpensHint,
            onSelected: (_) => onOpen(FilterGroup.distance),
          ),
          const SizedBox(width: FmwSpacing.s2),
          FmwFilterChip(
            label: filtersLabel,
            selected: n > 0,
            semanticHint: l.feedChipOpensHint,
            onSelected: (_) => onOpen(FilterGroup.day),
          ),
        ],
      ),
    );
  }
}

enum FeedBannerKind { info, warning }

/// A calm inline banner above the list: icon, words and an optional action.
/// A live region, so a screen reader hears it once when it appears.
class FeedBanner extends StatelessWidget {
  const FeedBanner({
    super.key,
    required this.message,
    this.kind = FeedBannerKind.info,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final FeedBannerKind kind;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final warn = kind == FeedBannerKind.warning;
    return Padding(
      padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, 0),
      child: Semantics(
        liveRegion: true,
        container: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: warn ? FmwColors.warningTint : FmwColors.infoTint,
            borderRadius: BorderRadius.circular(FmwRadii.md),
          ),
          child: Padding(
            padding: const EdgeInsets.all(FmwSpacing.s3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  warn ? FmwIcons.warning : FmwIcons.info,
                  size: FmwSizes.icon,
                  color: warn ? FmwColors.warning : FmwColors.info,
                ),
                const SizedBox(width: FmwSpacing.s3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(message, style: FmwType.body),
                      if (actionLabel != null)
                        FmwButton(label: actionLabel!, kind: FmwButtonKind.text, expand: false, onPressed: onAction),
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

/// A plain status block with an icon, words and buttons (errors, offline, no
/// area). No drawing and no animation (WHIMSY section 11).
class StatusBlock extends StatelessWidget {
  const StatusBlock({super.key, required this.icon, required this.title, required this.body, this.actions = const []});

  final IconData icon;
  final String title;
  final String body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(FmwSpacing.s6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(child: Icon(icon, size: 40, color: FmwColors.ink2)),
              const SizedBox(height: FmwSpacing.s4),
              Semantics(
                header: true,
                child: Text(title, textAlign: TextAlign.center, style: FmwType.title1),
              ),
              const SizedBox(height: FmwSpacing.s2),
              Text(
                body,
                textAlign: TextAlign.center,
                style: FmwType.body.copyWith(color: FmwColors.ink2),
              ),
              for (final a in actions) ...[const SizedBox(height: FmwSpacing.s3), a],
            ],
          ),
        ),
      ),
    );
  }
}

/// Up to four skeleton cards, one pulse for the group. After the slow limit
/// the pulse stops and the line "Taking longer than usual." shows with Retry.
class FeedSkeleton extends StatelessWidget {
  const FeedSkeleton({super.key, required this.slow, required this.onRetry});

  final bool slow;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final cards = Column(
      children: [
        for (var i = 0; i < 4; i++) ...[const SkeletonJobCard(), const SizedBox(height: FmwSpacing.s3)],
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s3, FmwSizes.screenMargin, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            label: l.feedLoading,
            child: ExcludeSemantics(
              // A static copy (no pulse) once the load is slow.
              child: slow
                  ? MediaQuery(
                      data: MediaQuery.of(context).copyWith(disableAnimations: true),
                      child: SkeletonScope(child: cards),
                    )
                  : SkeletonScope(child: cards),
            ),
          ),
          if (slow) ...[
            Semantics(liveRegion: true, child: Text(l.commonSlow, style: FmwType.secondary)),
            FmwButton(label: l.commonRetry, kind: FmwButtonKind.secondary, expand: false, onPressed: onRetry),
          ],
        ],
      ),
    );
  }
}
