import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../app/work_providers.dart';
import '../../core/mode.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/work/work_models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_top_bar.dart';
import '../../widgets/screen_frame.dart';
import '../../widgets/skeleton.dart';
import '../seeker/feed/feed_parts.dart' show StatusBlock;
import '../../core/icons.dart';
import 'rating_parts.dart';

/// The ratings the caller received, as a worker or as an employer (`get_ratings`):
/// stars, the tag word and the month. Never who rated, which job or a finer date.
/// Only ratings already revealed are here, so nothing hints at one still hidden.
final ratingsProvider = FutureProvider.family<RatingsView, String>((ref, role) => ref.watch(workApiProvider).ratings(role));

class RatingsScreen extends ConsumerStatefulWidget {
  const RatingsScreen({super.key});

  @override
  ConsumerState<RatingsScreen> createState() => _RatingsScreenState();
}

class _RatingsScreenState extends ConsumerState<RatingsScreen> {
  @override
  void initState() {
    super.initState();
    // Always the server's latest: a rating can become visible at any time.
    Future.microtask(() {
      if (mounted) ref.invalidate(ratingsProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final role = ref.watch(modeProvider) == AppMode.seeker ? 'worker' : 'employer';
    final data = ref.watch(ratingsProvider(role));
    Future<void> reload() async {
      ref.invalidate(ratingsProvider(role));
      await ref.read(ratingsProvider(role).future).catchError((Object _) => const RatingsView());
    }

    return Scaffold(
      backgroundColor: FmwColors.paper,
      body: ScreenFrame(
        topBar: FmwTopBar.title(title: l.ratingsTitle, onBack: () => context.canPop() ? context.pop() : context.go(Routes.me)),
        child: data.when(
          loading: () => const Padding(padding: EdgeInsets.all(FmwSizes.screenMargin), child: SkeletonScope(child: SkeletonBox(height: 72))),
          error: (_, _) => StatusBlock(
            icon: FmwIcons.error,
            title: l.ratingsError,
            body: '',
            actions: [FmwButton(label: l.commonRetry, kind: FmwButtonKind.secondary, expand: false, onPressed: () => ref.invalidate(ratingsProvider(role)))],
          ),
          data: (v) => RefreshIndicator(
            onRefresh: reload,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(FmwSizes.screenMargin, FmwSpacing.s2, FmwSizes.screenMargin, FmwSpacing.s6),
              children: [
                if (v.count == 0 || v.avg == null)
                  Text(l.ratingsNone, style: FmwType.title3)
                else
                  Semantics(
                    header: true,
                    label: l.ratingSummarySpoken(v.avg!.toStringAsFixed(1), v.count),
                    excludeSemantics: true,
                    child: Text(l.ratingsSummary(v.avg!.toStringAsFixed(1), v.count), style: FmwType.title2),
                  ),
                const SizedBox(height: FmwSpacing.s2),
                Text(l.ratingsPrivacy, style: FmwType.secondary),
                const SizedBox(height: FmwSpacing.s4),
                for (final r in v.items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: FmwSpacing.s3),
                    child: Semantics(
                      container: true,
                      child: Wrap(
                        spacing: FmwSpacing.s3,
                        runSpacing: FmwSpacing.s1,
                        children: [
                          Text(l.ratingsStars(r.stars), style: FmwType.bodyStrong),
                          if (tagLabel(l, r.tag) case final t?) Text(t, style: FmwType.body),
                          if (monthText(r.month) case final m?) Text(m, style: FmwType.secondary),
                        ],
                      ),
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

/// "Dec 2026" from `YYYY-MM`.
String? monthText(String? ym) {
  if (ym == null || !RegExp(r'^\d{4}-\d{2}$').hasMatch(ym)) return null;
  final m = int.parse(ym.substring(5));
  if (m < 1 || m > 12) return null;
  return DateFormat('MMM yyyy').format(DateTime(int.parse(ym.substring(0, 4)), m));
}
