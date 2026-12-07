import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/launcher.dart';
import '../core/safe_report.dart';
import '../data/employer/job_models.dart' show MyPost, PostStatus;
import '../data/identity/api_error.dart';
import '../data/work/local_stores.dart';
import '../data/work/work_api.dart';
import '../data/work/work_models.dart';
import 'session.dart';

/// Applying, deciding and contact. main() and tests override it.
final workApiProvider = Provider<WorkApi>((ref) => throw UnimplementedError('workApiProvider must be overridden'));

/// Opens the dialler, WhatsApp and maps.
final contactLauncherProvider = Provider<ContactLauncher>((ref) => const UrlContactLauncher());

Duration? _noRetry(int retryCount, Object error) => null;

/// A saved My Jobs list older than this is never shown.
const Duration myJobsCacheMaxAge = Duration(hours: 24);

/// After this long a first load says it is slow.
const Duration workSlowAfter = Duration(seconds: 8);

const int closedPageSize = 20;
const int listPageSize = 50;

/// Reports an unexpected failure (code only) and sends an ended session back to
/// the login path. Never called with a number, a name or an address.
void handleWorkError(Ref ref, ApiError e, StackTrace? s, String source) {
  if (e.code == ApiErrorCode.unauthorized) {
    unawaited(ref.read(sessionProvider.notifier).refresh().catchError((Object _) {}));
  } else if (e.code == ApiErrorCode.server || e.code == ApiErrorCode.unknown) {
    reportCaught(ref.read(crashReporterProvider), e, s, source: source);
  }
}

// ---------------------------------------------------------------------------
// K08 My Jobs
// ---------------------------------------------------------------------------

enum LoadPhase { loading, ready, failed }

/// How a closed application ended when the worker did it on this phone (the
/// server row alone cannot tell "left standby" from "cancelled").
enum OwnClose { leftStandby, cancelled }

@immutable
class MyJobsState {
  const MyJobsState({
    this.phase = LoadPhase.loading,
    this.items = const [],
    this.counts = const {},
    this.closedNext,
    this.loadingMore = false,
    this.moreFailed = false,
    this.loadedAt,
    this.fromCache = false,
    this.offline = false,
    this.refreshFailed = false,
    this.slow = false,
    this.error,
    this.updated = const {},
    this.changeSerial = 0,
    this.nowConfirmed,
    this.ownClose = const {},
  });

  final LoadPhase phase;

  /// All loaded rows, each bucket in the server's order.
  final List<MyApplication> items;
  final Map<MyBucket, int> counts;
  final ListCursor? closedNext;
  final bool loadingMore;
  final bool moreFailed;
  final DateTime? loadedAt;

  /// The list is the saved copy from the phone.
  final bool fromCache;
  final bool offline;
  final bool refreshFailed;
  final bool slow;
  final ApiError? error;

  /// Application ids that changed while the app was open (the "Updated" dot).
  final Set<String> updated;
  final int changeSerial;

  /// Title of a job that just became confirmed, for the spoken announcement.
  final String? nowConfirmed;
  final Map<String, OwnClose> ownClose;

  List<MyApplication> inBucket(MyBucket b) => [
    for (final i in items)
      if (i.bucket == b) i,
  ];

  MyApplication? byId(String id) {
    for (final i in items) {
      if (i.id == id) return i;
    }
    return null;
  }

  int count(MyBucket b) => counts[b] ?? 0;
  bool get isEmpty => MyBucket.values.every((b) => count(b) == 0) && items.isEmpty;

  MyJobsState copyWith({
    LoadPhase? phase,
    List<MyApplication>? items,
    Map<MyBucket, int>? counts,
    ListCursor? closedNext,
    bool clearNext = false,
    bool? loadingMore,
    bool? moreFailed,
    DateTime? loadedAt,
    bool? fromCache,
    bool? offline,
    bool? refreshFailed,
    bool? slow,
    ApiError? error,
    bool clearError = false,
    Set<String>? updated,
    int? changeSerial,
    String? nowConfirmed,
    Map<String, OwnClose>? ownClose,
  }) => MyJobsState(
    phase: phase ?? this.phase,
    items: items ?? this.items,
    counts: counts ?? this.counts,
    closedNext: clearNext ? null : (closedNext ?? this.closedNext),
    loadingMore: loadingMore ?? this.loadingMore,
    moreFailed: moreFailed ?? this.moreFailed,
    loadedAt: loadedAt ?? this.loadedAt,
    fromCache: fromCache ?? this.fromCache,
    offline: offline ?? this.offline,
    refreshFailed: refreshFailed ?? this.refreshFailed,
    slow: slow ?? this.slow,
    error: clearError ? null : (error ?? this.error),
    updated: updated ?? this.updated,
    changeSerial: changeSerial ?? this.changeSerial,
    nowConfirmed: nowConfirmed ?? this.nowConfirmed,
    ownClose: ownClose ?? this.ownClose,
  );
}

/// The worker's applications. Screens call [refresh] on open, on pull down, on
/// return to the app and every 60 seconds while visible.
class MyJobsController extends Notifier<MyJobsState> {
  int _gen = 0;
  Timer? _slow;
  Future<void>? _running;

  WorkApi get _api => ref.read(workApiProvider);
  DateTime _now() => ref.read(clockProvider)();

  @override
  MyJobsState build() {
    // A new user starts clean (nothing of the previous account stays in memory).
    ref.watch(sessionProvider.select((s) => s.me?.userId));
    ref.onDispose(() {
      _gen++;
      _slow?.cancel();
      _running = null;
    });
    return const MyJobsState();
  }

  /// [own] is true right after the worker's own action, which is not marked as "Updated".
  Future<void> refresh({bool own = false}) {
    final running = _running;
    if (running != null && !own) return running;
    final f = _load(own: own);
    _running = f;
    return f.whenComplete(() {
      if (identical(_running, f)) _running = null;
    });
  }

  Future<void> _load({required bool own}) async {
    final userId = ref.read(sessionProvider).me?.userId ?? '';
    if (userId.isEmpty) return;
    final gen = ++_gen;
    if (state.phase != LoadPhase.ready) {
      state = state.copyWith(phase: LoadPhase.loading, clearError: true, slow: false);
      _slow?.cancel();
      _slow = Timer(workSlowAfter, () {
        if (gen == _gen && state.phase == LoadPhase.loading) state = state.copyWith(slow: true);
      });
    }
    try {
      final first = await _api.myApplications(MyBucket.confirmed, limit: listPageSize);
      final counts = first.counts;
      final items = [...first.items];
      ListCursor? next;
      for (final b in [MyBucket.pending, MyBucket.standby, MyBucket.closed]) {
        if ((counts[b] ?? 0) == 0) continue;
        final page = await _api.myApplications(b, limit: b == MyBucket.closed ? closedPageSize : listPageSize);
        items.addAll(page.items);
        if (b == MyBucket.closed) next = page.next;
      }
      if (gen != _gen) return;
      _slow?.cancel();
      _apply(items, counts, next, own: own);
      unawaited(ref.read(myJobsCacheProvider).write(userId, SavedJobs(savedAt: _now(), items: items, counts: counts)));
    } on ApiError catch (e, s) {
      if (gen != _gen) return;
      _slow?.cancel();
      handleWorkError(ref, e, s, 'my_jobs');
      await _failed(e, userId, gen);
    }
  }

  void _apply(List<MyApplication> items, Map<MyBucket, int> counts, ListCursor? next, {required bool own}) {
    final previous = state.phase == LoadPhase.ready && !state.fromCache ? {for (final i in state.items) i.id: i} : null;
    final updated = {...state.updated};
    String? confirmedTitle;
    var changed = false;
    if (previous != null && !own) {
      for (final i in items) {
        final was = previous[i.id];
        if (was == null) continue;
        final differs =
            was.bucket != i.bucket ||
            was.status != i.status ||
            was.standbyPosition != i.standbyPosition ||
            was.underReview != i.underReview;
        if (!differs) continue;
        changed = true;
        updated.add(i.id);
        if (was.bucket != MyBucket.confirmed && i.bucket == MyBucket.confirmed) confirmedTitle = i.title;
      }
    }
    state = MyJobsState(
      phase: LoadPhase.ready,
      items: items,
      counts: counts,
      closedNext: next,
      loadedAt: _now(),
      updated: updated,
      changeSerial: changed ? state.changeSerial + 1 : state.changeSerial,
      nowConfirmed: confirmedTitle,
      ownClose: state.ownClose,
    );
  }

  Future<void> _failed(ApiError e, String userId, int gen) async {
    final offline = e.code == ApiErrorCode.network;
    if (state.phase == LoadPhase.ready) {
      state = state.copyWith(offline: offline, refreshFailed: !offline, error: e, loadingMore: false);
      return;
    }
    SavedJobs? saved;
    try {
      saved = await ref.read(myJobsCacheProvider).read(userId);
    } catch (_) {
      saved = null;
    }
    if (gen != _gen) return;
    if (saved != null && _now().difference(saved.savedAt) <= myJobsCacheMaxAge) {
      state = MyJobsState(
        phase: LoadPhase.ready,
        items: saved.items,
        counts: saved.counts,
        loadedAt: saved.savedAt,
        fromCache: true,
        offline: offline,
        refreshFailed: !offline,
        error: e,
        ownClose: state.ownClose,
      );
      return;
    }
    state = MyJobsState(phase: LoadPhase.failed, error: e, offline: offline);
  }

  Future<void> loadMoreClosed() async {
    final next = state.closedNext;
    if (next == null || state.loadingMore) return;
    final gen = _gen;
    state = state.copyWith(loadingMore: true, moreFailed: false);
    try {
      final page = await _api.myApplications(MyBucket.closed, limit: closedPageSize, after: next);
      if (gen != _gen) return;
      final have = {for (final i in state.items) i.id};
      state = state.copyWith(
        items: [
          ...state.items,
          for (final i in page.items)
            if (have.add(i.id)) i,
        ],
        closedNext: page.next,
        clearNext: page.next == null,
        loadingMore: false,
      );
    } on ApiError catch (e, s) {
      if (gen != _gen) return;
      handleWorkError(ref, e, s, 'my_jobs_page');
      state = state.copyWith(loadingMore: false, moreFailed: true);
    }
  }

  void opened(String applicationId) {
    if (!state.updated.contains(applicationId)) return;
    state = state.copyWith(updated: {...state.updated}..remove(applicationId));
  }

  void rememberClose(String applicationId, OwnClose how) =>
      state = state.copyWith(ownClose: {...state.ownClose, applicationId: how});

  /// A plain withdraw: drop what was remembered, because the same application
  /// id comes back when a worker applies again.
  void forgetClose(String applicationId) {
    if (!state.ownClose.containsKey(applicationId)) return;
    state = state.copyWith(ownClose: {...state.ownClose}..remove(applicationId));
  }

  /// "Yes, I'm coming". Returns null on success (a second tap is a no-op on the
  /// server). A state error refreshes into whatever the booking is now.
  Future<ApiError?> confirmComing(String applicationId) async {
    try {
      await _api.confirmComing(applicationId);
      await refresh(own: true);
      return null;
    } on ApiError catch (e, s) {
      handleWorkError(ref, e, s, 'confirm_coming');
      if (e.code != ApiErrorCode.network) await refresh(own: true);
      return e;
    }
  }
}

final myJobsProvider = NotifierProvider<MyJobsController, MyJobsState>(MyJobsController.new);

/// The exact place of a confirmed booking. In memory only, dropped when the
/// screen closes, never cached to disk.
final jobPlaceProvider = FutureProvider.autoDispose.family<JobPlace, String>(
  (ref, applicationId) => ref.watch(workApiProvider).jobPlace(applicationId),
  retry: _noRetry,
);

// ---------------------------------------------------------------------------
// E08 Applicants
// ---------------------------------------------------------------------------

@immutable
class ApplicantsState {
  const ApplicantsState({
    this.phase = LoadPhase.loading,
    this.job,
    this.counts = const {},
    this.items = const {},
    this.next = const {},
    this.error,
    this.offline = false,
    this.slow = false,
    this.changeSerial = 0,
    this.movedUp,
    this.cancelled,
  });

  final LoadPhase phase;
  final ApplicantJob? job;
  final Map<ApplicantBucket, int> counts;
  final Map<ApplicantBucket, List<ApplicantRow>> items;
  final Map<ApplicantBucket, ListCursor?> next;
  final ApiError? error;
  final bool offline;
  final bool slow;
  final int changeSerial;

  /// Names for the "{name} cancelled." and "{backup} moved up." lines.
  final String? movedUp;
  final String? cancelled;

  List<ApplicantRow> rows(ApplicantBucket b) => items[b] ?? const [];
  int count(ApplicantBucket b) => counts[b] ?? 0;
}

/// One job's applicants. Never cached to disk (S4-Q27).
class ApplicantsController extends Notifier<ApplicantsState> {
  ApplicantsController(this.jobId);
  final String jobId;

  int _gen = 0;
  Timer? _slow;

  @override
  ApplicantsState build() {
    ref.watch(sessionProvider.select((s) => s.me?.userId));
    ref.onDispose(() {
      _gen++;
      _slow?.cancel();
    });
    return const ApplicantsState();
  }

  Future<void> refresh({bool own = false}) async {
    final api = ref.read(workApiProvider);
    final gen = ++_gen;
    if (state.phase != LoadPhase.ready) {
      state = const ApplicantsState();
      _slow?.cancel();
      _slow = Timer(workSlowAfter, () {
        if (gen == _gen && state.phase == LoadPhase.loading) state = const ApplicantsState(slow: true);
      });
    }
    try {
      final first = await api.applicants(jobId, ApplicantBucket.pending, limit: listPageSize);
      final items = <ApplicantBucket, List<ApplicantRow>>{ApplicantBucket.pending: first.items};
      final next = <ApplicantBucket, ListCursor?>{ApplicantBucket.pending: first.next};
      for (final b in [ApplicantBucket.confirmed, ApplicantBucket.backup, ApplicantBucket.closed]) {
        if ((first.counts[b] ?? 0) == 0) continue;
        final page = await api.applicants(jobId, b, limit: listPageSize);
        items[b] = page.items;
        next[b] = page.next;
      }
      if (gen != _gen) return;
      _slow?.cancel();
      _apply(first.job, first.counts, items, next, own: own);
    } on ApiError catch (e, s) {
      if (gen != _gen) return;
      _slow?.cancel();
      handleWorkError(ref, e, s, 'applicants');
      final offline = e.code == ApiErrorCode.network;
      state = state.phase == LoadPhase.ready
          ? ApplicantsState(
              phase: LoadPhase.ready,
              job: state.job,
              counts: state.counts,
              items: state.items,
              next: state.next,
              error: e,
              offline: offline,
              changeSerial: state.changeSerial,
            )
          : ApplicantsState(phase: LoadPhase.failed, error: e, offline: offline);
    }
  }

  void _apply(
    ApplicantJob job,
    Map<ApplicantBucket, int> counts,
    Map<ApplicantBucket, List<ApplicantRow>> items,
    Map<ApplicantBucket, ListCursor?> next, {
    required bool own,
  }) {
    var serial = state.changeSerial;
    String? movedUp = state.movedUp;
    String? cancelled = state.cancelled;
    if (state.phase == LoadPhase.ready && !own) {
      String signature(Map<ApplicantBucket, List<ApplicantRow>> m) => [
        for (final b in ApplicantBucket.values)
          for (final r in m[b] ?? const <ApplicantRow>[]) '${r.applicationId}:${r.status.name}:${r.saidYes}',
      ].join('|');
      if (signature(state.items) != signature(items)) {
        serial++;
        final wasBackup = {for (final r in state.rows(ApplicantBucket.backup)) r.applicationId};
        final wasConfirmed = {for (final r in state.rows(ApplicantBucket.confirmed)) r.applicationId};
        for (final r in items[ApplicantBucket.confirmed] ?? const <ApplicantRow>[]) {
          if (wasBackup.contains(r.applicationId)) movedUp = r.displayName;
        }
        for (final r in items[ApplicantBucket.closed] ?? const <ApplicantRow>[]) {
          if (r.status == AppStatus.withdrawn && wasConfirmed.contains(r.applicationId)) cancelled = r.displayName;
        }
      }
    }
    state = ApplicantsState(
      phase: LoadPhase.ready,
      job: job,
      counts: counts,
      items: items,
      next: next,
      changeSerial: serial,
      movedUp: movedUp,
      cancelled: cancelled,
    );
  }

  Future<void> loadMore(ApplicantBucket b) async {
    final cursor = state.next[b];
    if (cursor == null) return;
    final gen = _gen;
    try {
      final page = await ref.read(workApiProvider).applicants(jobId, b, limit: listPageSize, after: cursor);
      if (gen != _gen) return;
      final have = {for (final r in state.rows(b)) r.applicationId};
      state = ApplicantsState(
        phase: LoadPhase.ready,
        job: page.job,
        counts: page.counts,
        items: {
          ...state.items,
          b: [
            ...state.rows(b),
            for (final r in page.items)
              if (have.add(r.applicationId)) r,
          ],
        },
        next: {...state.next, b: page.next},
        changeSerial: state.changeSerial,
        movedUp: state.movedUp,
        cancelled: state.cancelled,
      );
    } on ApiError catch (e, s) {
      handleWorkError(ref, e, s, 'applicants_page');
    }
  }
}

final applicantsProvider = NotifierProvider.autoDispose.family<ApplicantsController, ApplicantsState, String>(
  ApplicantsController.new,
);

// ---------------------------------------------------------------------------
// Accept and Reject with the 5 second undo (DS 5.12, S4-Q22)
// ---------------------------------------------------------------------------

const Duration undoWindow = Duration(seconds: 5);

@immutable
class PendingDecision {
  const PendingDecision({required this.jobId, required this.applicationId, required this.name, required this.accept, this.sending = false});
  final String jobId;
  final String applicationId;
  final String name;
  final bool accept;

  /// The undo window is over and the call is on its way.
  final bool sending;
}

@immutable
class DecisionResult {
  const DecisionResult({required this.decision, this.outcome, this.error});
  final PendingDecision decision;
  final DecideOutcome? outcome;
  final ApiError? error;
}

/// Decisions waiting for their undo window. It lives outside the screen, so a
/// decision is still sent when the screen is left or the app goes to the
/// background ([flush]). A killed app loses what was waiting (accepted risk).
class DecisionQueue extends Notifier<Map<String, PendingDecision>> {
  final Map<String, Timer> _timers = {};
  final StreamController<DecisionResult> _results = StreamController<DecisionResult>.broadcast();

  Stream<DecisionResult> get results => _results.stream;

  @override
  Map<String, PendingDecision> build() {
    ref.watch(sessionProvider.select((s) => s.me?.userId));
    ref.onDispose(() {
      for (final t in _timers.values) {
        t.cancel();
      }
      _timers.clear();
    });
    return const {};
  }

  void schedule(PendingDecision d) {
    if (state.containsKey(d.applicationId)) return;
    state = {...state, d.applicationId: d};
    _timers[d.applicationId] = Timer(undoWindow, () => _send(d.applicationId));
  }

  void undo(String applicationId) {
    final d = state[applicationId];
    if (d == null || d.sending) return;
    _timers.remove(applicationId)?.cancel();
    state = {...state}..remove(applicationId);
  }

  /// Sends everything still waiting, at once.
  void flush() {
    for (final id in [...state.keys]) {
      _send(id);
    }
  }

  Future<void> _send(String applicationId) async {
    final d = state[applicationId];
    if (d == null || d.sending) return;
    _timers.remove(applicationId)?.cancel();
    state = {
      ...state,
      applicationId: PendingDecision(jobId: d.jobId, applicationId: d.applicationId, name: d.name, accept: d.accept, sending: true),
    };
    DecisionResult result;
    try {
      final outcome = await ref.read(workApiProvider).decide(applicationId, accept: d.accept);
      result = DecisionResult(decision: d, outcome: outcome);
    } on ApiError catch (e, s) {
      handleWorkError(ref, e, s, 'decide');
      result = DecisionResult(decision: d, error: e);
    }
    // ignore: deprecated_member_use
    if (ref.exists(applicantsProvider(d.jobId))) {
      await ref.read(applicantsProvider(d.jobId).notifier).refresh(own: true);
    }
    state = {...state}..remove(applicationId);
    _results.add(result);
  }
}

final decisionQueueProvider = NotifierProvider<DecisionQueue, Map<String, PendingDecision>>(DecisionQueue.new);

// ---------------------------------------------------------------------------
// "{n} waiting" on My Posts
// ---------------------------------------------------------------------------

/// Waiting applicants per post. There is no batch call, so each live post asks
/// `list_applicants` for one row and reads the count.
class WaitingCounts extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() {
    ref.watch(sessionProvider.select((s) => s.me?.userId));
    return const {};
  }

  Future<void> refresh(List<MyPost> posts) async {
    final api = ref.read(workApiProvider);
    final next = {...state};
    for (final p in posts.where((p) => p.status == PostStatus.live || p.status == PostStatus.filled).take(20)) {
      try {
        final page = await api.applicants(p.id, ApplicantBucket.pending, limit: 1);
        next[p.id] = page.counts[ApplicantBucket.pending] ?? 0;
      } on ApiError catch (e, s) {
        handleWorkError(ref, e, s, 'waiting_counts');
        if (e.code == ApiErrorCode.network) break;
      }
    }
    if (!mapEquals(next, state)) state = next;
  }
}

final waitingCountsProvider = NotifierProvider<WaitingCounts, Map<String, int>>(WaitingCounts.new);
