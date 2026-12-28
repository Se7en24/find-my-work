import 'package:find_my_work/data/alerts/alert_models.dart';
import 'package:find_my_work/data/alerts/alerts_api.dart';
import 'package:find_my_work/data/identity/api_error.dart';

/// The Alerts centre on a list in memory. Mirrors the 5b-1 contract: newest
/// first, a cursor pair, per-space unread counts, idempotent mark read.
class FakeAlertsApi implements AlertsApi {
  FakeAlertsApi({List<AlertEntry>? items}) : items = items ?? [];

  List<AlertEntry> items;
  RescueState rescueState = const RescueState();

  final List<String> calls = [];
  final List<({String token, String platform, String? version, bool? showDetails})> registered = [];
  final List<String> unregistered = [];
  final List<List<String>> markedRead = [];
  final List<({AlertSpace space, DateTime upTo})> markedAll = [];
  final List<List<String>> deleted = [];

  ApiError? listError;
  ApiError? moreError;
  ApiError? unreadError;
  ApiError? markError;
  ApiError? deleteError;
  ApiError? registerError;
  ApiError? rescueError;
  int listCalls = 0;
  int pageSize = 30;

  AlertEntry item(
    String id,
    AlertType type, {
    AlertSpace space = AlertSpace.seeker,
    DateTime? at,
    bool read = false,
    Map<String, Object?> payload = const {},
    String? jobTitle,
    DateTime? startAt,
    int? amountInr,
  }) => AlertEntry(
    jobTitle: jobTitle,
    startAt: startAt,
    amountInr: amountInr,
    id: id,
    type: type,
    space: space,
    createdAt: at ?? DateTime.utc(2026, 11, 22, 5),
    readAt: read ? DateTime.utc(2026, 11, 22, 6) : null,
    payload: payload,
  );

  List<AlertEntry> _sorted(AlertSpace s) =>
      [...items.where((i) => i.space == s)]..sort((a, b) {
        final c = b.createdAt.compareTo(a.createdAt);
        return c != 0 ? c : b.id.compareTo(a.id);
      });

  @override
  Future<AlertsPage> list(AlertSpace space, {int limit = 30, AlertCursor? after}) async {
    calls.add('list:${space.name}');
    listCalls++;
    if (after != null && moreError != null) throw moreError!;
    if (listError != null) throw listError!;
    var rows = _sorted(space);
    if (after != null) {
      final at = DateTime.parse(after.before);
      rows = [
        for (final r in rows)
          if (r.createdAt.isBefore(at) || (r.createdAt.isAtSameMomentAs(at) && r.id.compareTo(after.beforeId) < 0)) r,
      ];
    }
    final take = limit < pageSize ? limit : pageSize;
    final page = rows.take(take).toList();
    final more = rows.length > take;
    return AlertsPage(
      items: page,
      hasMore: more,
      next: more ? AlertCursor(page.last.createdAt.toUtc().toIso8601String(), page.last.id) : null,
    );
  }

  @override
  Future<UnreadCounts> unread() async {
    calls.add('unread');
    if (unreadError != null) throw unreadError!;
    int n(AlertSpace s) => items.where((i) => i.space == s && i.unread).length;
    return UnreadCounts(seeker: n(AlertSpace.seeker), employer: n(AlertSpace.employer));
  }

  @override
  Future<void> markRead(List<String> ids) async {
    calls.add('markRead');
    if (markError != null) throw markError!;
    markedRead.add(ids);
    final at = DateTime.utc(2026, 11, 22, 7);
    items = [for (final i in items) ids.contains(i.id) ? i.asRead(at) : i];
  }

  @override
  Future<void> markAllRead(AlertSpace space, DateTime upTo) async {
    calls.add('markAll');
    if (markError != null) throw markError!;
    markedAll.add((space: space, upTo: upTo));
    final at = DateTime.utc(2026, 11, 22, 7);
    items = [for (final i in items) i.space == space ? i.asRead(at) : i];
  }

  @override
  Future<void> delete(List<String> ids) async {
    calls.add('delete');
    if (deleteError != null) throw deleteError!;
    deleted.add(ids);
    items = [for (final i in items) if (!ids.contains(i.id)) i];
  }

  @override
  Future<RescueState> rescue({int limit = 20}) async {
    calls.add('rescue');
    if (rescueError != null) throw rescueError!;
    return rescueState;
  }

  final List<bool> hideCalls = [];
  ApiError? hideError;

  @override
  Future<void> hideRescue(bool hidden) async {
    calls.add('hide');
    if (hideError != null) throw hideError!;
    hideCalls.add(hidden);
    rescueState = RescueState(day: rescueState.day, jobs: rescueState.jobs, hidden: hidden);
  }

  bool lastShowDetails = true;

  @override
  Future<bool> registerDevice(String token, {required String platform, String? appVersion, bool? showDetails}) async {
    calls.add('register');
    if (registerError != null) throw registerError!;
    registered.add((token: token, platform: platform, version: appVersion, showDetails: showDetails));
    lastShowDetails = showDetails ?? lastShowDetails;
    return lastShowDetails;
  }

  @override
  Future<void> unregisterDevice(String token) async {
    calls.add('unregister');
    unregistered.add(token);
  }
}
