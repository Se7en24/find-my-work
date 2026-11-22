import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../core/app_config.dart';
import '../../core/mode.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/fmw_chip.dart';
import '../../widgets/fmw_snackbar.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/job_card.dart';
import '../../widgets/screen_frame.dart';
import '../shell/mode_sheet.dart';

/// K02 nearby jobs feed (UX 2.3), mock data only.
class JobsScreen extends ConsumerWidget {
  const JobsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final now = ref.watch(nowProvider);
    final jobs = ref.watch(feedProvider);
    final filters = ref.watch(feedFilterProvider);

    String label(FeedFilter f) => switch (f) {
      FeedFilter.today => l.filterToday,
      FeedFilter.thisWeek => l.filterThisWeek,
      FeedFilter.catering => l.categoryCatering,
      FeedFilter.workshop => l.categoryWorkshop,
      FeedFilter.delivery => l.categoryDelivery,
      FeedFilter.shop => l.categoryShop,
    };

    return ScreenFrame(
      topBar: FmwTopBar.home(
        mode: AppMode.seeker,
        onModeTap: () => showModeSheet(context, ref),
        area: AppConfig.area,
        onBellTap: () => context.go(Routes.alerts),
      ),
      child: ListView(
        padding: const EdgeInsets.only(bottom: FmwSpacing.s6),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FmwSizes.screenMargin,
              FmwSpacing.s2,
              FmwSizes.screenMargin,
              FmwSpacing.s2,
            ),
            child: Semantics(header: true, child: Text(l.jobsHeader, style: FmwType.title1)),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: FmwSizes.screenMargin),
            child: Row(
              children: [
                for (final f in FeedFilter.values) ...[
                  FmwFilterChip(
                    label: label(f),
                    selected: filters.contains(f),
                    onSelected: (_) => ref.read(feedFilterProvider.notifier).toggle(f),
                  ),
                  const SizedBox(width: FmwSpacing.s2),
                ],
              ],
            ),
          ),
          const SizedBox(height: FmwSpacing.s2),
          if (jobs.isEmpty)
            SizedBox(
              height: 320,
              child: EmptyState(title: l.emptyFeedTitle, body: l.emptyFeedBody),
            )
          else
            for (final job in jobs)
              Padding(
                padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, 0, FmwSizes.screenMargin, FmwSpacing.s3),
                child: JobCard(job: job, now: now, onTap: () => showFmwSnack(context, l.snackDetailLater)),
              ),
        ],
      ),
    );
  }
}
