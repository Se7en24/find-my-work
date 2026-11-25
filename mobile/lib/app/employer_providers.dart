import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/safe_report.dart';
import '../data/employer/employer_jobs_api.dart';
import '../data/employer/job_models.dart';
import '../data/identity/api_error.dart';
import '../features/employer/post/post_logic.dart';
import 'session.dart';

/// The employer side of jobs. main() and tests override it.
final employerJobsApiProvider = Provider<EmployerJobsApi>(
  (ref) => throw UnimplementedError('employerJobsApiProvider must be overridden'),
);

/// Categories with names from `categories.label_en`.
final postCategoriesProvider = FutureProvider<List<PostCategory>>((ref) => ref.watch(employerJobsApiProvider).categories());

/// Limits for this employer (lead time, caps, pay thresholds).
final postRulesProvider = Provider<PostRules>(
  (ref) => PostRules.from(ref.watch(sessionProvider.select((s) => s.me?.employer)), ref.watch(publicConfigProvider).value),
);

/// The post form's typed values. Lives for the session; a new user starts clean.
class PostDraftNotifier extends Notifier<PostDraft> {
  @override
  PostDraft build() {
    ref.watch(sessionProvider.select((s) => s.me?.userId));
    return PostDraft();
  }

  /// Applies [change] to a copy and publishes it.
  void edit(void Function(PostDraft d) change) {
    final next = state.clone();
    change(next);
    state = next;
  }

  /// Forgets everything and makes a new request id (after a success, a held
  /// result, or "Start over").
  void reset() {
    final next = PostDraft()..epoch = state.epoch + 1;
    state = next;
  }
}

final postDraftProvider = NotifierProvider<PostDraftNotifier, PostDraft>(PostDraftNotifier.new);

@immutable
class MyPostsState {
  const MyPostsState({this.posts, this.loading = false, this.error, this.updatedAt});

  /// Null until the first successful load.
  final List<MyPost>? posts;
  final bool loading;
  final ApiError? error;
  final DateTime? updatedAt;

  bool get hasData => posts != null;
}

/// My own posts, read from the database. Keeps the last good list in memory so
/// an error or a lost connection shows the old cards with a banner.
class MyPostsNotifier extends Notifier<MyPostsState> {
  int _generation = 0;

  @override
  MyPostsState build() {
    final user = ref.watch(sessionProvider.select((s) => s.me?.userId));
    if (user == null || user.isEmpty) return const MyPostsState();
    Future.microtask(refresh);
    return const MyPostsState(loading: true);
  }

  Future<void> refresh() async {
    final gen = ++_generation;
    state = MyPostsState(posts: state.posts, loading: true, updatedAt: state.updatedAt);
    try {
      final rows = await ref.read(employerJobsApiProvider).myPosts();
      if (gen != _generation) return;
      state = MyPostsState(posts: rows, updatedAt: ref.read(clockProvider)());
    } on ApiError catch (e, s) {
      if (gen != _generation) return;
      if (e.code == ApiErrorCode.unauthorized) {
        unawaited(ref.read(sessionProvider.notifier).refresh().catchError((Object _) {}));
      } else if (e.code != ApiErrorCode.network) {
        reportCaught(ref.read(crashReporterProvider), e, s, source: 'my_posts');
      }
      state = MyPostsState(posts: state.posts, error: e, updatedAt: state.updatedAt);
    }
  }
}

final myPostsProvider = NotifierProvider<MyPostsNotifier, MyPostsState>(MyPostsNotifier.new);

/// How many posts hold an active slot (open, filled or under review), for the limit message.
final activePostCountProvider = Provider<int?>((ref) {
  final posts = ref.watch(myPostsProvider).posts;
  if (posts == null) return null;
  return posts.where((p) => p.status == PostStatus.live || p.status == PostStatus.underReview || p.status == PostStatus.filled).length;
});
