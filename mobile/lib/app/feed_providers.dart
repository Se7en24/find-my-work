import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/format.dart';
import '../core/safe_report.dart';
import '../data/employer/job_models.dart' show PayType;
import '../data/feed/feed_api.dart';
import '../data/feed/feed_cache.dart';
import '../data/feed/feed_models.dart';
import '../data/identity/api_error.dart';
import 'session.dart';

/// The worker's side of jobs. main() and tests override it.
final feedApiProvider = Provider<FeedApi>((ref) => throw UnimplementedError('feedApiProvider must be overridden'));

/// Feed rules from `get_public_config().limits.feed`, or the plan's defaults until it loads.
final feedConfigProvider = Provider<FeedConfig>(
  (ref) => ref.watch(publicConfigProvider).value?.feed ?? const FeedConfig(),
);

/// Category names from `categories.label_en` (active rows, table order).
/// No automatic retries: the person taps Retry (a hidden retry loop would repeat calls).
Duration? _noRetry(int retryCount, Object error) => null;

final feedCategoriesProvider = FutureProvider<List<FeedCategory>>(
  (ref) => ref.watch(feedApiProvider).categories(),
  retry: _noRetry,
);

/// What the app knows about where this worker looks for work. The feed sends
/// the area id and the distance; coordinates never leave the server (G26).
typedef SeekerPlace = ({String userId, int? areaId, int radiusKm});

final seekerPlaceProvider = Provider<SeekerPlace>((ref) {
  return ref.watch(
    sessionProvider.select(
      (s) => (userId: s.me?.userId ?? '', areaId: s.me?.seeker?.areaId, radiusKm: s.me?.seeker?.radiusKm ?? 10),
    ),
  );
});

/// The chips and the filter sheet share this one value. It lives for the
/// session and starts clean for a new user, so it resets at log out. The
/// distance returns to the profile distance each time the app starts.
class FeedFiltersNotifier extends Notifier<FeedFilters> {
  @override
  FeedFilters build() {
    ref.watch(sessionProvider.select((s) => s.me?.userId));
    return FeedFilters.none;
  }

  void set(FeedFilters f) => state = f;
  void clear() => state = FeedFilters.none;

  /// A quick day chip: one choice at a time, tapping it again clears it.
  void toggleDay(DayChoice d) => state = state.copyWith(day: state.day == d ? DayChoice.any : d);
}

final feedFiltersProvider = NotifierProvider<FeedFiltersNotifier, FeedFilters>(FeedFiltersNotifier.new);

/// Pure rules of the feed, kept apart so they are tested without a widget tree.
abstract final class FeedRules {
  /// The IST days a day choice means, as `yyyy-MM-dd`, from the instant [now].
  /// The phone's own zone never matters (S3-10).
  static (String?, String?) dateRange(FeedFilters f, DateTime now) {
    final today = FmwFormat.ist(now);
    String plus(int n) => FmwFormat.dayKey(DateTime.utc(today.year, today.month, today.day + n));
    switch (f.day) {
      case DayChoice.any:
        return (null, null);
      case DayChoice.today:
        return (plus(0), plus(0));
      case DayChoice.tomorrow:
        return (plus(1), plus(1));
      case DayChoice.next7:
        return (plus(0), plus(6));
      case DayChoice.picked:
        final d = f.pickedDay;
        if (d == null) return (null, null);
        final k = FmwFormat.dayKey(DateTime.utc(d.year, d.month, d.day));
        return (k, k);
    }
  }

  static FeedQuery query(
    FeedFilters f, {
    required int areaId,
    required int radiusKm,
    required DateTime now,
    required int limit,
    FeedCursor? cursor,
    int? radiusM,
    int? beyondM,
  }) {
    final (from, to) = dateRange(f, now);
    return FeedQuery(
      areaId: areaId,
      radiusM: radiusM ?? radiusKm * 1000,
      dateFrom: from,
      dateTo: to,
      categories: f.categories.toList()..sort(),
      payType: f.payType,
      payMin: f.payType == null ? null : f.payMin,
      limit: limit,
      cursor: cursor,
      beyondM: beyondM,
    );
  }

  /// Cards whose start has passed are dropped when a saved list is read.
  static List<FeedJob> dropStarted(List<FeedJob> rows, DateTime now) => [
    for (final r in rows)
      if (r.startAt.isAfter(now)) r,
  ];
}

enum FeedPhase {
  /// First load (or a changed filter): the skeleton shows.
  loading,

  /// A list, possibly empty, is on screen.
  ready,

  /// The first load failed and nothing saved can be shown.
  failed,

  /// The worker has no saved area (G26).
  noArea,

  /// The account has no worker profile yet (SEEKER_PROFILE_REQUIRED).
  needsSetup,
}

@immutable
class FeedState {
  const FeedState({
    this.phase = FeedPhase.loading,
    this.rows = const [],
    this.farther = const [],
    this.hasMore = false,
    this.complete = false,
    this.loadingMore = false,
    this.moreFailed = false,
    this.refreshing = false,
    this.refreshFailed = false,
    this.savedAt,
    this.offline = false,
    this.slow = false,
    this.backOnline = false,
    this.error,
    this.serial = 0,
  });

  final FeedPhase phase;

  /// The server order, exactly as given (no client sort, S3-09).
  final List<FeedJob> rows;

  /// "Farther away" rows (thin supply), at most 5, no paging.
  final List<FeedJob> farther;
  final bool hasMore;

  /// Every job in range is in [rows] (so the count is exact and the end marker shows).
  final bool complete;
  final bool loadingMore;
  final bool moreFailed;
  final bool refreshing;
  final bool refreshFailed;

  /// Set when the list on screen is a saved copy that was not refreshed.
  final DateTime? savedAt;
  final bool offline;
  final bool slow;
  final bool backOnline;
  final ApiError? error;

  /// Goes up every time a fresh first page arrives, so the screen announces the result once.
  final int serial;

  FeedState copyWith({
    FeedPhase? phase,
    List<FeedJob>? rows,
    List<FeedJob>? farther,
    bool? hasMore,
    bool? complete,
    bool? loadingMore,
    bool? moreFailed,
    bool? refreshing,
    bool? refreshFailed,
    DateTime? savedAt,
    bool clearSaved = false,
    bool? offline,
    bool? slow,
    bool? backOnline,
    ApiError? error,
    bool clearError = false,
    int? serial,
  }) => FeedState(
    phase: phase ?? this.phase,
    rows: rows ?? this.rows,
    farther: farther ?? this.farther,
    hasMore: hasMore ?? this.hasMore,
    complete: complete ?? this.complete,
    loadingMore: loadingMore ?? this.loadingMore,
    moreFailed: moreFailed ?? this.moreFailed,
    refreshing: refreshing ?? this.refreshing,
    refreshFailed: refreshFailed ?? this.refreshFailed,
    savedAt: clearSaved ? null : (savedAt ?? this.savedAt),
    offline: offline ?? this.offline,
    slow: slow ?? this.slow,
    backOnline: backOnline ?? this.backOnline,
    error: clearError ? null : (error ?? this.error),
    serial: serial ?? this.serial,
  );

  /// How many jobs in range are on screen (the "Farther away" rows are extra).
  int get inRangeCount => rows.length;
}

/// A saved first page younger than this paints at once while a quiet refresh
/// runs. An older one shows a skeleton and is used only if the call fails.
const Duration feedCacheFresh = Duration(minutes: 10);

/// A saved first page older than this is never shown.
const Duration feedCacheMaxAge = Duration(hours: 24);

/// After this long without an answer the skeleton says it is slow.
const Duration feedSlowAfter = Duration(seconds: 8);

/// The worker's feed: first page, next pages, pull to refresh, thin supply,
/// the saved copy. A change of area, filters or user rebuilds it from page 1.
class FeedController extends Notifier<FeedState> {
  int _gen = 0;
  int _build = 0;
  Timer? _slowTimer;
  Timer? _onlineTimer;
  bool _wasOffline = false;

  FeedApi get _api => ref.read(feedApiProvider);
  DateTime _now() => ref.read(clockProvider)();

  @override
  FeedState build() {
    final place = ref.watch(seekerPlaceProvider);
    final filters = ref.watch(feedFiltersProvider);
    final build = ++_build;
    ref.onDispose(() {
      _build++;
      _gen++;
      _slowTimer?.cancel();
      _onlineTimer?.cancel();
    });
    if (place.userId.isEmpty) return const FeedState(phase: FeedPhase.loading);
    if (place.areaId == null) return const FeedState(phase: FeedPhase.noArea);
    Future.microtask(() {
      if (build == _build) _loadFirst(place, filters);
    });
    return const FeedState(phase: FeedPhase.loading);
  }

  /// Pull to refresh and the Retry buttons.
  Future<void> refresh() => _loadFirst(ref.read(seekerPlaceProvider), ref.read(feedFiltersProvider), pull: true);

  String _cacheKey(SeekerPlace p, FeedFilters f) => '${p.areaId}|${p.radiusKm}|${f.key}';

  Future<void> _loadFirst(SeekerPlace place, FeedFilters filters, {bool pull = false}) async {
    final areaId = place.areaId;
    if (areaId == null) {
      state = const FeedState(phase: FeedPhase.noArea);
      return;
    }
    final gen = ++_gen;
    final cfg = ref.read(feedConfigProvider);
    final cache = ref.read(feedCacheProvider);
    final key = _cacheKey(place, filters);
    final now = _now();

    CachedFeed? saved;
    try {
      saved = await cache.read(userId: place.userId, key: key);
    } catch (_) {
      saved = null;
    }
    if (gen != _gen) return;
    if (saved != null && now.difference(saved.savedAt) > feedCacheMaxAge) saved = null;
    final fresh = saved != null && now.difference(saved.savedAt) < feedCacheFresh;

    if (pull && state.phase == FeedPhase.ready) {
      state = state.copyWith(refreshing: true, refreshFailed: false);
    } else if (fresh) {
      state = FeedState(
        phase: FeedPhase.ready,
        rows: FeedRules.dropStarted(saved.rows, now),
        farther: FeedRules.dropStarted(saved.farther, now),
        complete: saved.rows.length < cfg.pageSize,
        refreshing: true,
      );
    } else {
      state = const FeedState(phase: FeedPhase.loading);
      _slowTimer?.cancel();
      _slowTimer = Timer(feedSlowAfter, () {
        if (gen == _gen && state.phase == FeedPhase.loading) state = state.copyWith(slow: true);
      });
    }

    try {
      final first = await _fetchFirst(areaId, filters.distanceKm ?? place.radiusKm, filters, cfg);
      if (gen != _gen) return;
      _slowTimer?.cancel();
      final announced = state.serial + 1;
      final wasOffline = _wasOffline;
      _wasOffline = false;
      state = FeedState(
        phase: FeedPhase.ready,
        rows: first.rows,
        farther: first.farther,
        hasMore: first.rows.length >= cfg.pageSize,
        complete: first.rows.length < cfg.pageSize,
        serial: announced,
        backOnline: wasOffline,
      );
      if (wasOffline) {
        _onlineTimer?.cancel();
        _onlineTimer = Timer(const Duration(seconds: 2), () {
          if (gen == _gen) state = state.copyWith(backOnline: false);
        });
      }
      if (first.complete) {
        unawaited(
          cache.write(
            userId: place.userId,
            key: key,
            page: CachedFeed(savedAt: _now(), rows: first.rows, farther: first.farther),
          ),
        );
      }
    } on ApiError catch (e, s) {
      if (gen != _gen) return;
      _slowTimer?.cancel();
      await _onFirstLoadError(e, s, saved, cfg, pull: pull);
    }
  }

  Future<void> _onFirstLoadError(
    ApiError e,
    StackTrace s,
    CachedFeed? saved,
    FeedConfig cfg, {
    required bool pull,
  }) async {
    switch (e.code) {
      case ApiErrorCode.unauthorized:
        unawaited(ref.read(sessionProvider.notifier).refresh().catchError((Object _) {}));
        state = FeedState(phase: FeedPhase.failed, error: e);
        return;
      case ApiErrorCode.seekerProfileRequired:
        state = const FeedState(phase: FeedPhase.needsSetup);
        return;
      case ApiErrorCode.areaRequired:
        state = const FeedState(phase: FeedPhase.noArea);
        return;
      default:
    }
    final offline = e.code == ApiErrorCode.network;
    if (!offline) reportCaught(ref.read(crashReporterProvider), e, s, source: 'feed');
    _wasOffline = offline;
    if (pull && state.phase == FeedPhase.ready && state.savedAt == null) {
      // A failed refresh keeps the list on screen and says so.
      state = state.copyWith(refreshing: false, refreshFailed: true, offline: offline);
      return;
    }
    if (saved != null) {
      final now = _now();
      state = FeedState(
        phase: FeedPhase.ready,
        rows: FeedRules.dropStarted(saved.rows, now),
        farther: FeedRules.dropStarted(saved.farther, now),
        complete: saved.rows.length < cfg.pageSize,
        savedAt: saved.savedAt,
        offline: offline,
        refreshFailed: !offline,
        serial: state.serial + 1,
      );
      return;
    }
    state = FeedState(phase: FeedPhase.failed, error: e, offline: offline);
  }

  Future<({List<FeedJob> rows, List<FeedJob> farther, bool complete})> _fetchFirst(
    int areaId,
    int radiusKm,
    FeedFilters filters,
    FeedConfig cfg,
  ) async {
    final now = _now();
    final base = FeedRules.query(filters, areaId: areaId, radiusKm: radiusKm, now: now, limit: cfg.pageSize);
    final rows = await _api.nearbyJobs(base);
    var farther = <FeedJob>[];
    var complete = true;
    // Thin supply (G29): only at the default distance, only when fewer than the
    // threshold are in range. A chosen distance is respected.
    if (filters.distanceKm == null && rows.length < cfg.thinSupplyThreshold) {
      try {
        final more = await _api.nearbyJobs(
          FeedRules.query(
            filters,
            areaId: areaId,
            radiusKm: radiusKm,
            now: now,
            limit: cfg.fartherMax,
            radiusM: cfg.radiusMaxM,
            beyondM: radiusKm * 1000,
          ),
        );
        final have = {for (final r in rows) r.id};
        farther = [
          for (final r in more)
            if (!have.contains(r.id)) r,
        ].take(cfg.fartherMax).toList();
      } on ApiError {
        // The section is left out and the in-range answer stands (UX 2.18.4).
        complete = false;
      }
    }
    return (rows: rows, farther: farther, complete: complete);
  }

  /// The next page, from the four cursor values of the last row. The scroll
  /// trigger passes [auto]; it does not try again after a failure (only the
  /// Retry button does), so a broken connection cannot loop.
  Future<void> loadMore({bool auto = false}) async {
    final s = state;
    if (s.phase != FeedPhase.ready || !s.hasMore || s.loadingMore || s.rows.isEmpty) return;
    if (auto && s.moreFailed) return;
    final cursor = s.rows.last.cursor;
    final place = ref.read(seekerPlaceProvider);
    final areaId = place.areaId;
    if (cursor == null || areaId == null) return;
    final gen = _gen;
    final cfg = ref.read(feedConfigProvider);
    state = s.copyWith(loadingMore: true, moreFailed: false);
    try {
      final filters = ref.read(feedFiltersProvider);
      final page = await _api.nearbyJobs(
        FeedRules.query(
          filters,
          areaId: areaId,
          radiusKm: filters.distanceKm ?? place.radiusKm,
          now: _now(),
          limit: cfg.pageSize,
          cursor: cursor,
        ),
      );
      if (gen != _gen) return;
      final have = {for (final r in state.rows) r.id};
      final added = [
        for (final r in page)
          if (have.add(r.id)) r,
      ];
      final more = page.length >= cfg.pageSize;
      state = state.copyWith(rows: [...state.rows, ...added], hasMore: more, complete: !more, loadingMore: false);
    } on ApiError catch (e, st) {
      if (gen != _gen) return;
      if (e.code != ApiErrorCode.network) reportCaught(ref.read(crashReporterProvider), e, st, source: 'feed_page');
      state = state.copyWith(loadingMore: false, moreFailed: true);
    }
  }
}

final feedControllerProvider = NotifierProvider<FeedController, FeedState>(FeedController.new);

/// One job in full. Throws [ApiErrorCode.jobNotFound] when it is not visible.
final jobDetailProvider = FutureProvider.autoDispose.family<JobDetail, String>((ref, jobId) async {
  final place = ref.watch(seekerPlaceProvider);
  final areaId = place.areaId;
  if (areaId == null) throw const ApiError(ApiErrorCode.areaRequired);
  return ref.watch(feedApiProvider).getJob(jobId, areaId: areaId);
}, retry: _noRetry);

/// The pay minimums offered for a pay type.
List<int> payMinOptions(FeedConfig cfg, PayType t) => cfg.payMinOptions[t] ?? const [];
