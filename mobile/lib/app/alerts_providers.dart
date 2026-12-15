import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/mode.dart';
import '../core/push_gateway.dart';
import '../core/safe_report.dart';
import '../data/alerts/alert_models.dart';
import '../data/alerts/alerts_api.dart';
import '../data/alerts/alerts_store.dart';
import '../data/identity/api_error.dart';
import '../data/work/work_models.dart' show MyBucket;
import 'providers.dart';
import 'session.dart';
import 'work_providers.dart' show LoadPhase;

/// The Alerts centre and device calls. main() and tests override it.
final alertsApiProvider = Provider<AlertsApi>((ref) => throw UnimplementedError('alertsApiProvider must be overridden'));

/// The saved last page. The default keeps nothing; main() gives the file.
final alertsCacheProvider = Provider<AlertsCache>((ref) => const NoAlertsCache());

/// Small per-person settings kept on the phone.
final alertPrefsProvider = Provider<AlertPrefs>((ref) => MemoryAlertPrefs());

/// The phone side of push. 5b-1 has only the fake and the "unavailable" gateway.
final pushGatewayProvider = Provider<PushGateway>((ref) => const UnavailablePushGateway());

/// Shown to the server with the device registration.
const String appVersionName = '1.0.0+1';

AlertSpace spaceOf(AppMode m) => m == AppMode.seeker ? AlertSpace.seeker : AlertSpace.employer;
AppMode modeOf(AlertSpace s) => s == AlertSpace.seeker ? AppMode.seeker : AppMode.employer;

String _user(Ref ref) => ref.read(sessionProvider).me?.userId ?? '';

// ---------------------------------------------------------------------------
// Unread counts (the bell badge, the Me dot, the other-space line)
// ---------------------------------------------------------------------------

class UnreadController extends Notifier<UnreadCounts> {
  int _gen = 0;

  @override
  UnreadCounts build() {
    ref.watch(sessionProvider.select((s) => s.me?.userId));
    ref.onDispose(() => _gen++);
    return const UnreadCounts();
  }

  /// Reads both spaces in one call. A failure keeps the old numbers.
  Future<void> refresh() async {
    if (_user(ref).isEmpty) return;
    final gen = ++_gen;
    try {
      final c = await ref.read(alertsApiProvider).unread();
      if (gen == _gen && ref.mounted) state = c;
    } on ApiError catch (e, s) {
      if (e.code == ApiErrorCode.unauthorized) {
        unawaited(ref.read(sessionProvider.notifier).refresh().catchError((Object _) {}));
      } else if (e.code != ApiErrorCode.network) {
        reportCaught(ref.read(crashReporterProvider), e, s, source: 'unread_count');
      }
    }
  }

  void setSpace(AlertSpace s, int n) => state = state.withSpace(s, n < 0 ? 0 : n);
}

final unreadProvider = NotifierProvider<UnreadController, UnreadCounts>(UnreadController.new);

// ---------------------------------------------------------------------------
// The list (one space at a time: the active one)
// ---------------------------------------------------------------------------

const int alertsPageSize = 30;

@immutable
class AlertsState {
  const AlertsState({
    this.phase = LoadPhase.loading,
    this.items = const [],
    this.hasMore = false,
    this.next,
    this.loadingMore = false,
    this.moreFailed = false,
    this.fromCache = false,
    this.offline = false,
    this.refreshFailed = false,
    this.error,
    this.announce,
    this.markedAllSerial = 0,
  });

  final LoadPhase phase;
  final List<AlertEntry> items;
  final bool hasMore;
  final AlertCursor? next;
  final bool loadingMore;
  final bool moreFailed;

  /// The rows come from the saved copy on the phone.
  final bool fromCache;
  final bool offline;

  /// The last refresh failed and rows are on screen anyway.
  final bool refreshFailed;
  final ApiError? error;

  /// A row that arrived while the screen was open (one polite announcement).
  final AlertEntry? announce;
  final int markedAllSerial;

  int get unread => items.where((i) => i.unread).length;

  AlertsState copyWith({
    LoadPhase? phase,
    List<AlertEntry>? items,
    bool? hasMore,
    AlertCursor? next,
    bool clearNext = false,
    bool? loadingMore,
    bool? moreFailed,
    bool? fromCache,
    bool? offline,
    bool? refreshFailed,
    ApiError? error,
    bool clearError = false,
    AlertEntry? announce,
    bool clearAnnounce = false,
    int? markedAllSerial,
  }) => AlertsState(
    phase: phase ?? this.phase,
    items: items ?? this.items,
    hasMore: hasMore ?? this.hasMore,
    next: clearNext ? null : (next ?? this.next),
    loadingMore: loadingMore ?? this.loadingMore,
    moreFailed: moreFailed ?? this.moreFailed,
    fromCache: fromCache ?? this.fromCache,
    offline: offline ?? this.offline,
    refreshFailed: refreshFailed ?? this.refreshFailed,
    error: clearError ? null : (error ?? this.error),
    announce: clearAnnounce ? null : (announce ?? this.announce),
    markedAllSerial: markedAllSerial ?? this.markedAllSerial,
  );
}

class AlertsController extends Notifier<AlertsState> {
  int _gen = 0;
  Future<void>? _running;
  late AlertSpace _space;
  late String _userId;

  /// Reads that could not be sent yet. Memory only; replayed on the next refresh.
  final Set<String> _queuedRead = {};
  DateTime? _queuedAllUpTo;

  AlertsApi get _api => ref.read(alertsApiProvider);
  DateTime _now() => ref.read(clockProvider)();
  AlertSpace get space => _space;

  @override
  AlertsState build() {
    _userId = ref.watch(sessionProvider.select((s) => s.me?.userId)) ?? '';
    _space = spaceOf(ref.watch(modeProvider));
    ref.onDispose(() {
      _gen++;
      _running = null;
    });
    if (_userId.isEmpty) return const AlertsState();
    Future.microtask(_restoreThenLoad);
    return const AlertsState();
  }

  Future<void> _restoreThenLoad() async {
    final user = _userId;
    final space = _space;
    final saved = await ref.read(alertsCacheProvider).read(user, space);
    if (!ref.mounted || user != _userId || space != _space) return;
    if (saved != null && state.phase == LoadPhase.loading) {
      state = state.copyWith(
        phase: LoadPhase.ready,
        items: saved.items,
        hasMore: saved.hasMore,
        next: saved.next,
        fromCache: true,
      );
    }
    await refresh();
  }

  /// Loads the first page again. A quiet failure keeps what is on screen.
  Future<void> refresh() {
    final running = _running;
    if (running != null) return running;
    final f = _load();
    _running = f;
    return f.whenComplete(() {
      if (identical(_running, f)) _running = null;
    });
  }

  Future<void> _load() async {
    if (_userId.isEmpty) return;
    final gen = ++_gen;
    final user = _userId;
    final space = _space;
    if (state.phase != LoadPhase.ready) state = state.copyWith(phase: LoadPhase.loading, clearError: true);
    try {
      await _replayQueue();
      final page = await _api.list(space, limit: alertsPageSize);
      if (!ref.mounted || gen != _gen) return;
      final known = {for (final i in state.items) i.id};
      final arrived = state.phase == LoadPhase.ready && !state.fromCache
          ? page.items.where((i) => i.unread && !known.contains(i.id)).firstOrNull
          : null;
      state = AlertsState(
        phase: LoadPhase.ready,
        items: page.items,
        hasMore: page.hasMore,
        next: page.next,
        announce: arrived,
        markedAllSerial: state.markedAllSerial,
      );
      unawaited(ref.read(alertsCacheProvider).write(user, space, SavedAlerts(savedAt: _now(), items: page.items, hasMore: page.hasMore, next: page.next)));
      unawaited(ref.read(unreadProvider.notifier).refresh());
    } on ApiError catch (e, s) {
      if (!ref.mounted || gen != _gen) return;
      if (e.code == ApiErrorCode.unauthorized) {
        unawaited(ref.read(sessionProvider.notifier).refresh().catchError((Object _) {}));
      } else if (e.code != ApiErrorCode.network) {
        reportCaught(ref.read(crashReporterProvider), e, s, source: 'list_notifications');
      }
      final offline = e.code == ApiErrorCode.network;
      state = state.phase == LoadPhase.ready
          ? state.copyWith(refreshFailed: true, offline: offline, error: e)
          : AlertsState(phase: LoadPhase.failed, error: e, offline: offline);
    }
  }

  Future<void> _replayQueue() async {
    final ids = _queuedRead.toList();
    final upTo = _queuedAllUpTo;
    if (upTo != null) {
      await _api.markAllRead(_space, upTo);
      _queuedAllUpTo = null;
    }
    if (ids.isNotEmpty) {
      await _api.markRead(ids);
      _queuedRead.removeAll(ids);
    }
  }

  Future<void> loadMore() async {
    final cursor = state.next;
    if (state.loadingMore || !state.hasMore || cursor == null || state.phase != LoadPhase.ready) return;
    final gen = _gen;
    state = state.copyWith(loadingMore: true, moreFailed: false);
    try {
      final page = await _api.list(_space, limit: alertsPageSize, after: cursor);
      if (!ref.mounted || gen != _gen) return;
      final have = {for (final i in state.items) i.id};
      state = state.copyWith(
        items: [...state.items, ...page.items.where((i) => !have.contains(i.id))],
        hasMore: page.hasMore,
        next: page.next,
        clearNext: page.next == null,
        loadingMore: false,
      );
    } on ApiError catch (e, s) {
      if (!ref.mounted || gen != _gen) return;
      if (e.code != ApiErrorCode.network) reportCaught(ref.read(crashReporterProvider), e, s, source: 'list_notifications_more');
      state = state.copyWith(loadingMore: false, moreFailed: true);
    }
  }

  List<AlertEntry> _withRead(Set<String> ids) {
    final at = _now();
    return [for (final i in state.items) ids.contains(i.id) ? i.asRead(at) : i];
  }

  /// Marks one row read before the screen opens (works offline: queued once).
  Future<void> markRead(String id) async {
    final row = state.items.where((i) => i.id == id).firstOrNull;
    if (row == null || !row.unread) return;
    state = state.copyWith(items: _withRead({id}));
    final unread = ref.read(unreadProvider.notifier);
    unread.setSpace(_space, ref.read(unreadProvider).of(_space) - 1);
    unawaited(ref.read(alertsCacheProvider).write(_userId, _space, _saved()));
    try {
      await _api.markRead([id]);
    } on ApiError catch (e) {
      if (e.code == ApiErrorCode.network || e.code == ApiErrorCode.server) _queuedRead.add(id);
    }
  }

  /// Marks every row of this space read.
  Future<void> markAllRead() async {
    final at = _now();
    state = state.copyWith(items: [for (final i in state.items) i.asRead(at)], markedAllSerial: state.markedAllSerial + 1);
    ref.read(unreadProvider.notifier).setSpace(_space, 0);
    unawaited(ref.read(alertsCacheProvider).write(_userId, _space, _saved()));
    try {
      await _api.markAllRead(_space, at);
    } on ApiError catch (e) {
      if (e.code == ApiErrorCode.network || e.code == ApiErrorCode.server) _queuedAllUpTo = at;
    }
  }

  /// Deletes one row. Returns false when the server refused (the row comes back).
  Future<bool> delete(String id) async {
    final before = state.items;
    final row = before.where((i) => i.id == id).firstOrNull;
    if (row == null) return true;
    state = state.copyWith(items: [for (final i in before) if (i.id != id) i]);
    try {
      await _api.delete([id]);
      _queuedRead.remove(id);
      unawaited(ref.read(alertsCacheProvider).write(_userId, _space, _saved()));
      unawaited(ref.read(unreadProvider.notifier).refresh());
      return true;
    } on ApiError {
      if (ref.mounted) state = state.copyWith(items: before);
      return false;
    }
  }

  SavedAlerts _saved() => SavedAlerts(savedAt: _now(), items: state.items, hasMore: state.hasMore, next: state.next);

  void announced() => state = state.copyWith(clearAnnounce: true);
}

final alertsProvider = NotifierProvider<AlertsController, AlertsState>(AlertsController.new);

// ---------------------------------------------------------------------------
// Push: permission, the device, the "Show job details" switch
// ---------------------------------------------------------------------------

@immutable
class PushState {
  const PushState({
    this.loaded = false,
    this.available = true,
    this.permission = PushPermission.notAsked,
    this.showDetails = true,
    this.bannerHidden = false,
  });

  final bool loaded;

  /// The build can show pushes at all (false until 5b-2 adds the real gateway).
  final bool available;
  final PushPermission permission;
  final bool showDetails;

  /// The "Alerts are off" banner was closed less than 7 days ago.
  final bool bannerHidden;

  bool get on => permission == PushPermission.granted;

  /// Alerts are off and the person has not hidden the banner.
  bool get showBanner => loaded && available && !on && !bannerHidden;

  PushState copyWith({bool? loaded, PushPermission? permission, bool? showDetails, bool? bannerHidden}) => PushState(
    loaded: loaded ?? this.loaded,
    available: available,
    permission: permission ?? this.permission,
    showDetails: showDetails ?? this.showDetails,
    bannerHidden: bannerHidden ?? this.bannerHidden,
  );
}

enum AlertAsk { afterApply, afterSend, firstAcceptance }

const String prefAsks = 'perm_asks';
const String prefBatterySeen = 'battery_seen';
const String prefShowDetails = 'show_details';
const String prefBannerUntil = 'banner_hidden_until';
const String prefRescueHidden = 'rescue_hidden_day';

class PushController extends Notifier<PushState> {
  String _userId = '';
  String? _registered;
  bool _deniedThisSession = false;
  Future<void>? _registering;
  StreamSubscription<String>? _sub;

  PushGateway get _gateway => ref.read(pushGatewayProvider);
  AlertPrefs get _prefs => ref.read(alertPrefsProvider);

  @override
  PushState build() {
    _userId = ref.watch(sessionProvider.select((s) => s.me?.userId)) ?? '';
    _registered = null;
    _deniedThisSession = false;
    ref.onDispose(() => _sub?.cancel());
    if (_userId.isEmpty) return const PushState();
    Future.microtask(_init);
    return const PushState();
  }

  Future<void> _init() async {
    final user = _userId;
    final perm = await _gateway.permission();
    final shown = await _prefs.get(user, prefShowDetails);
    final until = await _prefs.get(user, prefBannerUntil);
    if (!ref.mounted || user != _userId) return;
    state = PushState(
      loaded: true,
      available: _gateway.available,
      permission: perm,
      showDetails: shown is bool ? shown : true,
      bannerHidden: until is int && until > _now().millisecondsSinceEpoch,
    );
    await _sub?.cancel();
    _sub = _gateway.tokenRefreshed.listen((_) {
      _registered = null;
      unawaited(registerDevice());
    });
    await registerDevice();
  }

  DateTime _now() => ref.read(clockProvider)();

  /// Re-reads the phone's answer (on return to the app: the person may have
  /// turned alerts on in the phone's settings).
  Future<void> refreshPermission() async {
    if (_userId.isEmpty) return;
    final perm = await _gateway.permission();
    if (!ref.mounted) return;
    if (perm != state.permission) {
      state = state.copyWith(permission: perm);
      if (perm == PushPermission.granted) await registerDevice();
    }
  }

  /// Sends the device token to the server when alerts are on and a token exists.
  /// The same token and switch are sent once per session.
  Future<void> registerDevice() {
    final running = _registering;
    if (running != null) return running;
    final f = _register();
    _registering = f;
    return f.whenComplete(() {
      if (identical(_registering, f)) _registering = null;
    });
  }

  Future<void> _register() async {
    final user = _userId;
    if (user.isEmpty || state.permission != PushPermission.granted) return;
    final token = await _gateway.token();
    if (token == null || !ref.mounted || user != _userId) return;
    final key = '$token|${state.showDetails}';
    if (_registered == key) return;
    try {
      await ref.read(alertsApiProvider).registerDevice(token, platform: _gateway.platform, appVersion: appVersionName, showDetails: state.showDetails);
      _registered = key;
    } on ApiError catch (e, s) {
      if (e.code != ApiErrorCode.network) reportCaught(ref.read(crashReporterProvider), e, s, source: 'register_device');
    }
  }

  /// The "Show job details in alerts" switch. Returns false when the server
  /// could not be told (the switch goes back).
  Future<bool> setShowDetails(bool value) async {
    final before = state.showDetails;
    state = state.copyWith(showDetails: value);
    final key = _registered;
    _registered = null;
    final token = state.on ? await _gateway.token() : null;
    if (token != null) {
      try {
        await ref.read(alertsApiProvider).registerDevice(token, platform: _gateway.platform, appVersion: appVersionName, showDetails: value);
        _registered = '$token|$value';
      } on ApiError {
        _registered = key;
        if (ref.mounted) state = state.copyWith(showDetails: before);
        return false;
      }
    }
    await _prefs.set(_userId, prefShowDetails, value);
    return true;
  }

  /// Hides the banner for 7 days.
  Future<void> hideBanner() async {
    state = state.copyWith(bannerHidden: true);
    await _prefs.set(_userId, prefBannerUntil, _now().add(const Duration(days: 7)).millisecondsSinceEpoch);
  }

  /// The banner comes back (the person booked a job while alerts are off).
  Future<void> showBannerAgain() async {
    state = state.copyWith(bannerHidden: false);
    await _prefs.set(_userId, prefBannerUntil, null);
  }

  /// Whether our own sheet may be shown now: alerts are not on, the system
  /// dialog can still show, fewer than two asks so far, and no refusal in this session.
  Future<bool> mayAsk() async {
    if (_userId.isEmpty || _deniedThisSession) return false;
    final perm = await _gateway.permission();
    if (perm == PushPermission.granted) return false;
    if (perm == PushPermission.denied && !await _gateway.canAskAgain()) return false;
    final asks = await _prefs.get(_userId, prefAsks);
    return (asks is int ? asks : 0) < 2;
  }

  /// The one second chance (UX 2.1): only for someone who tapped "Not now" once.
  Future<bool> maySecondChance() async {
    if (!await mayAsk()) return false;
    final asks = await _prefs.get(_userId, prefAsks);
    return asks is int && asks == 1;
  }

  Future<void> noteAsked() async {
    final asks = await _prefs.get(_userId, prefAsks);
    await _prefs.set(_userId, prefAsks, (asks is int ? asks : 0) + 1);
  }

  /// "Allow alerts": the system dialog. Returns the phone's answer.
  Future<PushPermission> requestSystem() async {
    final answer = await _gateway.request();
    if (!ref.mounted) return answer;
    state = state.copyWith(permission: answer);
    if (answer == PushPermission.granted) {
      await registerDevice();
    } else {
      _deniedThisSession = true;
    }
    return answer;
  }

  /// The banner and settings row: the system dialog when it can still show, else the phone's page.
  Future<void> turnOn() async {
    if (await _gateway.canAskAgain() && state.permission != PushPermission.granted) {
      final a = await requestSystem();
      if (a == PushPermission.granted) return;
      if (await _gateway.canAskAgain()) return;
    }
    await _gateway.openAlertSettings();
  }

  Future<bool> openAlertSettings() => _gateway.openAlertSettings();
  Future<bool> openBatterySettings() => _gateway.openBatterySettings();
  bool get supportsBatteryGuide => _gateway.supportsBatteryGuide;

  Future<bool> batterySeen() async => (await _prefs.get(_userId, prefBatterySeen)) == true;
  Future<void> markBatterySeen() => _prefs.set(_userId, prefBatterySeen, true);
}

final pushProvider = NotifierProvider<PushController, PushState>(PushController.new);

// ---------------------------------------------------------------------------
// Same-day work (the rescue strip)
// ---------------------------------------------------------------------------

/// `rescue_jobs`. Read by the Jobs tab and the closed booking view.
final rescueProvider = FutureProvider<RescueState>((ref) {
  ref.watch(sessionProvider.select((s) => s.me?.userId));
  return ref.watch(alertsApiProvider).rescue();
}, retry: _noRetry);

Duration? _noRetry(int retryCount, Object error) => null;

/// The rescue day the worker hid (stored on the phone: the server has no hide call yet).
class RescueHiddenController extends Notifier<String?> {
  @override
  String? build() {
    final user = ref.watch(sessionProvider.select((s) => s.me?.userId)) ?? '';
    if (user.isNotEmpty) {
      Future.microtask(() async {
        final v = await ref.read(alertPrefsProvider).get(user, prefRescueHidden);
        if (ref.mounted && v is String) state = v;
      });
    }
    return null;
  }

  Future<void> hide(String day) async {
    state = day;
    await ref.read(alertPrefsProvider).set(ref.read(sessionProvider).me?.userId ?? '', prefRescueHidden, day);
  }

  Future<void> undo() async {
    state = null;
    await ref.read(alertPrefsProvider).set(ref.read(sessionProvider).me?.userId ?? '', prefRescueHidden, null);
  }
}

final rescueHiddenProvider = NotifierProvider<RescueHiddenController, String?>(RescueHiddenController.new);

/// "Rejected" opens My Jobs on the Closed chip: the alert asks, the screen takes it once.
class MyJobsChipRequest extends Notifier<MyBucket?> {
  @override
  MyBucket? build() => null;
  void ask(MyBucket b) => state = b;
  void clear() => state = null;
}

final myJobsChipRequestProvider = NotifierProvider<MyJobsChipRequest, MyBucket?>(MyJobsChipRequest.new);

/// Removes this phone's token at log out, while the login still works. Never
/// throws and waits one second at most (logging out works offline too; a stale
/// token is dropped by the server when the next person registers the phone).
Future<void> unregisterThisDevice(Ref ref, String userId) async {
  try {
    if (userId.isEmpty) return;
    final token = await ref.read(pushGatewayProvider).token();
    if (token == null) return;
    await ref.read(alertsApiProvider).unregisterDevice(token).timeout(const Duration(seconds: 1));
  } catch (_) {
    // Nothing to do: the next login on this phone takes the token over.
  }
}
