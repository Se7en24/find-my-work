import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/safe_report.dart';
import '../data/employer/draft_store.dart';
import '../data/employer/employer_jobs_api.dart';
import '../data/employer/job_models.dart';
import '../data/identity/api_error.dart';
import '../features/employer/post/draft_codec.dart';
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

/// The post form's typed values. A new user starts clean; the same user gets
/// the draft back from the phone for 7 days.
class PostDraftNotifier extends Notifier<PostDraft> {
  /// Writes run one after the other, so the last change wins.
  Future<void> _writes = Future<void>.value();
  bool _used = false;
  String _user = '';

  @override
  PostDraft build() {
    _user = ref.watch(sessionProvider.select((s) => s.me?.userId)) ?? '';
    _used = false;
    final user = _user;
    if (user.isNotEmpty) Future.microtask(() => _restore(user));
    return PostDraft();
  }

  Future<void> _restore(String user) async {
    final store = ref.read(postDraftStoreProvider);
    final saved = await store.read(user);
    // Never over what the person has already typed in this session.
    if (saved == null || !ref.mounted || _used || user != _user) return;
    final now = ref.read(clockProvider)().toUtc();
    if (now.difference(saved.savedAt.toUtc()) > draftMaxAge) {
      await store.clear();
      return;
    }
    final draft = draftFromJson(saved.data, now);
    if (draft == null) return;
    state = draft
      ..restored = true
      ..epoch = state.epoch + 1;
  }

  /// Applies [change] to a copy and publishes it.
  void edit(void Function(PostDraft d) change) {
    final next = state.clone();
    change(next);
    _used = true;
    state = next;
    _save(next);
  }

  void _save(PostDraft draft) {
    final user = _user;
    if (user.isEmpty) return;
    final store = ref.read(postDraftStoreProvider);
    final now = ref.read(clockProvider)().toUtc();
    final data = draft.isDirty ? draftToJson(draft, now) : null;
    _writes = _writes.then((_) => data == null ? store.clear() : store.write(user, SavedDraft(savedAt: now, data: data)));
  }

  /// Forgets everything and makes a new request id (after a success, a held
  /// result, or "Start over").
  void reset() {
    final next = PostDraft()..epoch = state.epoch + 1;
    _used = true;
    state = next;
    final store = ref.read(postDraftStoreProvider);
    _writes = _writes.then((_) => store.clear());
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
