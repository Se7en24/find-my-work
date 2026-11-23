import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/mode.dart';
import '../data/mock_data.dart';
import '../data/models.dart';
import 'session.dart';

/// Which side of the product the user is on. Drives the theme accent, the
/// bottom bar and the route set (the router redirects on change). It follows
/// the active space the server reports (see [sessionProvider]); the switch in
/// the Me tab goes through [SessionController.switchSpace].
class ModeNotifier extends Notifier<AppMode> {
  @override
  AppMode build() => ref.watch(sessionProvider.select((s) => s.me?.activeMode)) ?? AppMode.seeker;

  void set(AppMode mode) => state = mode;
}

final modeProvider = NotifierProvider<ModeNotifier, AppMode>(ModeNotifier.new);

/// "Now" is a provider so tests and previews can pin the clock.
final nowProvider = Provider<DateTime>((ref) => DateTime.now());

enum FeedFilter { today, thisWeek, catering, workshop, delivery, shop }

class FeedFilterNotifier extends Notifier<Set<FeedFilter>> {
  @override
  Set<FeedFilter> build() => {};

  void toggle(FeedFilter f) {
    final next = {...state};
    if (!next.remove(f)) next.add(f);
    state = next;
  }
}

final feedFilterProvider = NotifierProvider<FeedFilterNotifier, Set<FeedFilter>>(FeedFilterNotifier.new);

/// Mock feed, filtered. Date filters OR together, category filters OR
/// together, and the two groups AND.
final feedProvider = Provider<List<Job>>((ref) {
  final now = ref.watch(nowProvider);
  final filters = ref.watch(feedFilterProvider);
  final all = MockData.jobs(now);
  final today = DateTime(now.year, now.month, now.day);

  final dateFilters = filters.where((f) => f == FeedFilter.today || f == FeedFilter.thisWeek);
  final catFilters = filters.where((f) => f != FeedFilter.today && f != FeedFilter.thisWeek);

  bool dateOk(Job j) {
    if (dateFilters.isEmpty) return true;
    final day = DateTime(j.start.year, j.start.month, j.start.day);
    final diff = day.difference(today).inDays;
    return dateFilters.any((f) => f == FeedFilter.today ? diff == 0 : (diff >= 0 && diff < 7));
  }

  bool catOk(Job j) {
    if (catFilters.isEmpty) return true;
    return catFilters.any(
      (f) => switch (f) {
        FeedFilter.catering => j.category == JobCategory.catering,
        FeedFilter.workshop => j.category == JobCategory.workshop,
        FeedFilter.delivery => j.category == JobCategory.delivery,
        FeedFilter.shop => j.category == JobCategory.shop,
        _ => false,
      },
    );
  }

  return all.where((j) => dateOk(j) && catOk(j)).toList();
});

final myJobsProvider = Provider<List<MyJob>>((ref) => MockData.myJobs(ref.watch(nowProvider)));
final seekerAlertsProvider = Provider<List<AlertItem>>((ref) => MockData.alerts(ref.watch(nowProvider)));
final postsProvider = Provider<List<EmployerPost>>((ref) => MockData.posts(ref.watch(nowProvider)));
final applicantsProvider = Provider<List<Applicant>>((ref) => MockData.applicants);

final unreadAlertsProvider = Provider<int>((ref) {
  final mode = ref.watch(modeProvider);
  if (mode == AppMode.employer) return 0;
  return ref.watch(seekerAlertsProvider).where((a) => a.unread).length;
});
