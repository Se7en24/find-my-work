import 'package:find_my_work/app/alerts_providers.dart';
import 'package:find_my_work/app/providers.dart';
import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/alerts/alert_models.dart';
import 'package:find_my_work/data/alerts/alerts_store.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/features/alerts/alerts_view.dart';
import 'package:find_my_work/features/seeker/booking_screen.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fake_alerts.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';

/// Slice 5b-1 app side: the Alerts tab for both spaces (UX section 1).

const _net = ApiError(ApiErrorCode.network);

AlertEntry row(
  String id,
  AlertType type, {
  AlertSpace space = AlertSpace.seeker,
  double hoursAgo = 2,
  bool read = false,
  Map<String, Object?> payload = const {'job_id': 'job-1', 'application_id': 'app-1'},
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
  createdAt: feedNow.subtract(Duration(minutes: (hoursAgo * 60).round())),
  readAt: read ? feedNow.subtract(const Duration(minutes: 30)) : null,
  payload: payload,
);

FakeWorkApi worker() => FakeWorkApi(apps: [testApp(bucket: MyBucket.confirmed)]);

Future<ProviderContainer> openAlerts(
  WidgetTester t,
  FakeAlertsApi alerts, {
  AppMode mode = AppMode.seeker,
  FakeWorkApi? work,
  FakeEmployerJobs? posts,
  double textScale = 1.0,
  Size size = const Size(360, 1800),
  AlertsCache? cache,
  bool settle = true,
}) async {
  final c = await pumpApp(
    t,
    alerts: alerts,
    work: work ?? worker(),
    jobs: posts,
    mode: mode,
    textScale: textScale,
    size: size,
    now: feedNow,
    clock: TestClock(feedNow),
    alertsCache: cache,
    backend: mode == AppMode.employer ? FakeBackend(me: testMe(mode: mode)) : null,
  );
  c.read(routerProvider).go(mode == AppMode.seeker ? Routes.alerts : Routes.employerAlerts);
  if (settle) {
    await t.pumpAndSettle();
  } else {
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
  }
  return c;
}

Finder btn(String label) => find.widgetWithText(FmwButton, label);

void main() {
  setUpAll(loadAnekFont);

  group('the list (UX 1.1)', () {
    testWidgets('day groups, newest first, the job and the time come from the lists the app holds', (t) async {
      final api = FakeAlertsApi(items: [
        row('a', AlertType.applicationAccepted, hoursAgo: 2),
        row('b', AlertType.confirmAttendance, hoursAgo: 20, payload: {'job_id': 'job-1', 'application_id': 'app-1', 'kind': 'prompt'}),
        row('c', AlertType.applicationBackup, hoursAgo: 80),
      ]);
      await openAlerts(t, api);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Yesterday'), findsOneWidget);
      expect(find.text('Thu 19 Nov'), findsOneWidget);
      expect(find.text('You are confirmed'), findsOneWidget);
      expect(find.textContaining('Tea stall helper, Mon'), findsNWidgets(3));
      expect(find.text('Still coming?'), findsOneWidget);
      expect(find.text('2 hours ago'), findsOneWidget);
      // Newest first.
      expect(t.getTopLeft(find.text('You are confirmed')).dy, lessThan(t.getTopLeft(find.text('Still coming?')).dy));
      expect(find.text('Alerts older than 90 days are removed.'), findsOneWidget);
    });

    testWidgets('unread = the word New with the dot; read rows have neither; opening the tab marks nothing read', (t) async {
      final api = FakeAlertsApi(items: [
        row('a', AlertType.applicationAccepted),
        row('b', AlertType.applicationBackup, read: true, hoursAgo: 3),
      ]);
      await openAlerts(t, api);
      expect(find.text('New'), findsOneWidget);
      expect(api.markedRead, isEmpty);
      expect(api.markedAll, isEmpty);
    });

    testWidgets('the bell on the tab shows the count for this space, 9+ after nine', (t) async {
      final api = FakeAlertsApi(items: [for (var i = 0; i < 12; i++) row('r$i', AlertType.applicationBackup, hoursAgo: 1 + i / 10)]);
      await openAlerts(t, api);
      expect(find.text('9+'), findsOneWidget);
      final h = t.ensureSemantics();
      expect(find.bySemanticsLabel(RegExp(r'Alerts, 12 new alerts')), findsOneWidget);
      h.dispose();
    });

    testWidgets('the count is per space: employer rows do not badge the worker tab', (t) async {
      final api = FakeAlertsApi(items: [
        row('a', AlertType.applicationBackup),
        row('e1', AlertType.applicationReceived, space: AlertSpace.employer),
        row('e2', AlertType.applicationReceived, space: AlertSpace.employer),
      ]);
      await openAlerts(t, api);
      final h = t.ensureSemantics();
      expect(find.bySemanticsLabel(RegExp(r'Alerts, 1 new alert$')), findsOneWidget);
      h.dispose();
      expect(api.calls.where((c) => c == 'list:seeker'), isNotEmpty);
      expect(api.calls.contains('list:employer'), isFalse);
    });

    testWidgets('a row reads as one thing for a screen reader: Unread, title, body, age', (t) async {
      final api = FakeAlertsApi(items: [row('a', AlertType.applicationAccepted), row('b', AlertType.applicationBackup, read: true, hoursAgo: 3)]);
      await openAlerts(t, api);
      final h = t.ensureSemantics();
      final first = t.getSemantics(find.byType(AlertTile).first).label;
      expect(first.startsWith('Unread. You are confirmed. Tea stall helper, Mon'), isTrue, reason: first);
      expect(first.endsWith('2 hours ago'), isTrue);
      final second = t.getSemantics(find.byType(AlertTile).last).label;
      expect(second.startsWith('Unread'), isFalse);
      h.dispose();
    });

    testWidgets('no mock rows: a day with no alerts shows the empty state, worker and employer lines', (t) async {
      await openAlerts(t, FakeAlertsApi());
      expect(find.text('No alerts yet'), findsOneWidget);
      expect(find.text('We will tell you when something changes.'), findsOneWidget);
    });

    testWidgets('employer empty state in the employer space', (t) async {
      await openAlerts(t, FakeAlertsApi(), mode: AppMode.employer);
      expect(find.text('No alerts yet'), findsOneWidget);
      expect(find.text('You will see replies to your posts here.'), findsOneWidget);
    });
  });

  group('read, mark all read, delete (UX 1.2)', () {
    testWidgets('a tap marks the row read first, drops the count and opens the booking', (t) async {
      final api = FakeAlertsApi(items: [row('a', AlertType.applicationAccepted), row('b', AlertType.applicationBackup, hoursAgo: 3)]);
      final c = await openAlerts(t, api);
      await t.tap(find.text('You are confirmed'));
      await t.pumpAndSettle();
      expect(api.markedRead, [
        ['a'],
      ]);
      expect(find.byType(BookingScreen), findsOneWidget);
      expect(c.read(unreadProvider).seeker, 1);
    });

    testWidgets('Mark all read shows only when something is unread, marks this space and says so', (t) async {
      final api = FakeAlertsApi(items: [row('a', AlertType.applicationAccepted), row('b', AlertType.applicationBackup, hoursAgo: 3)]);
      await openAlerts(t, api);
      expect(btn('Mark all read'), findsOneWidget);
      await t.tap(btn('Mark all read'));
      await t.pumpAndSettle();
      expect(api.markedAll.single.space, AlertSpace.seeker);
      expect(find.text('All alerts marked read'), findsOneWidget);
      expect(find.text('New'), findsNothing);
      expect(btn('Mark all read'), findsNothing);
    });

    testWidgets('no Mark all read when everything is read', (t) async {
      await openAlerts(t, FakeAlertsApi(items: [row('a', AlertType.applicationBackup, read: true)]));
      expect(btn('Mark all read'), findsNothing);
    });

    testWidgets('mark read works offline: the row reads at once and the call is replayed on the next refresh', (t) async {
      final api = FakeAlertsApi(items: [row('a', AlertType.applicationBackup), row('b', AlertType.applicationBackup, hoursAgo: 3)]);
      final c = await openAlerts(t, api);
      api.markError = _net;
      await t.tap(find.text('Mark all read'));
      await t.pumpAndSettle();
      expect(find.text('New'), findsNothing);
      expect(api.markedAll, isEmpty);
      api.markError = null;
      await c.read(alertsProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(api.markedAll.length, 1, reason: 'sent once when the phone is back');
      await c.read(alertsProvider.notifier).refresh();
      expect(api.markedAll.length, 1, reason: 'not again');
    });

    testWidgets('delete asks first, removes the row and calls the server; Keep leaves it', (t) async {
      final api = FakeAlertsApi(items: [row('a', AlertType.applicationBackup)]);
      await openAlerts(t, api);
      await t.longPress(find.byType(AlertTile));
      await t.pumpAndSettle();
      expect(find.text('Delete this alert?'), findsOneWidget);
      await t.tap(btn('Keep'));
      await t.pumpAndSettle();
      expect(find.byType(AlertTile), findsOneWidget);
      await t.longPress(find.byType(AlertTile));
      await t.pumpAndSettle();
      await t.tap(btn('Delete'));
      await t.pumpAndSettle();
      expect(api.deleted, [
        ['a'],
      ]);
      expect(find.byType(AlertTile), findsNothing);
      expect(find.text('Alert deleted'), findsOneWidget);
      expect(find.text('No alerts yet'), findsOneWidget);
    });

    testWidgets('a refused delete brings the row back with a plain line', (t) async {
      final api = FakeAlertsApi(items: [row('a', AlertType.applicationBackup)])..deleteError = const ApiError(ApiErrorCode.server);
      await openAlerts(t, api);
      await t.longPress(find.byType(AlertTile));
      await t.pumpAndSettle();
      await t.tap(btn('Delete'));
      await t.pumpAndSettle();
      expect(find.byType(AlertTile), findsOneWidget);
      expect(find.text('Could not delete. Try again.'), findsOneWidget);
    });

    testWidgets('screen reader actions on a row: Mark as read (only while unread) and Delete alert', (t) async {
      final api = FakeAlertsApi(items: [row('a', AlertType.applicationBackup)]);
      await openAlerts(t, api);
      final h = t.ensureSemantics();
      final data = t.getSemantics(find.byType(AlertTile)).getSemanticsData();
      final labels = data.customSemanticsActionIds!.map((id) => CustomSemanticsAction.getAction(id)!.label).toSet();
      expect(labels, {'Mark as read', 'Delete alert'});
      h.dispose();
    });
  });

  group('error, offline and paging (UX 1.4)', () {
    testWidgets('a failed first load with nothing saved is an error with Retry, never "No alerts yet"', (t) async {
      final api = FakeAlertsApi(items: [row('a', AlertType.applicationBackup)])..listError = const ApiError(ApiErrorCode.server);
      await openAlerts(t, api);
      expect(find.text('Could not load your alerts'), findsOneWidget);
      expect(find.text('No alerts yet'), findsNothing);
      api.listError = null;
      await t.tap(btn('Retry'));
      await t.pumpAndSettle();
      expect(find.byType(AlertTile), findsOneWidget);
    });

    testWidgets('offline with a saved page: the saved rows and one line, pull to retry', (t) async {
      final cache = MemoryAlertsCache();
      final api = FakeAlertsApi(items: [row('a', AlertType.applicationBackup)]);
      await openAlerts(t, api, cache: cache);
      expect(await cache.read('u1', AlertSpace.seeker), isNotNull, reason: 'the first page was saved');
      // A new start with the phone offline.
      final offline = FakeAlertsApi()..listError = _net;
      await openAlerts(t, offline, cache: cache);
      expect(find.byType(AlertTile), findsOneWidget);
      expect(find.text('Could not refresh. Pull down to try again.'), findsOneWidget);
      expect(find.text('No alerts yet'), findsNothing);
    });

    testWidgets('30 a page: the next page loads near the end, then the footer shows once', (t) async {
      final api = FakeAlertsApi(items: [for (var i = 0; i < 45; i++) row('r${i.toString().padLeft(2, '0')}', AlertType.applicationBackup, hoursAgo: 1 + i / 20, read: true)]);
      await openAlerts(t, api, size: const Size(360, 800));
      expect(api.listCalls, 1);
      expect(find.text('Alerts older than 90 days are removed.'), findsNothing);
      await t.dragUntilVisible(find.text('Alerts older than 90 days are removed.'), find.byType(ListView).first, const Offset(0, -400), maxIteration: 80);
      await t.pumpAndSettle();
      expect(api.calls.where((c) => c.startsWith('list:')).length, 2, reason: 'one more page');
      final c = ProviderScope.containerOf(t.element(find.byType(AlertsView)));
      expect(c.read(alertsProvider).items.length, 45);
      expect(c.read(alertsProvider).hasMore, isFalse);
    });

    testWidgets('the cursor is the pair the server gave back', (t) async {
      final api = FakeAlertsApi(items: [for (var i = 0; i < 35; i++) row('r${i.toString().padLeft(2, '0')}', AlertType.applicationBackup, hoursAgo: 1 + i / 20, read: true)]);
      final c = await openAlerts(t, api);
      final s = c.read(alertsProvider);
      expect(s.hasMore, isTrue);
      expect(s.next?.beforeId, s.items.last.id);
      await c.read(alertsProvider.notifier).loadMore();
      expect(c.read(alertsProvider).items.map((i) => i.id).toSet().length, 35, reason: 'no row twice');
    });

    testWidgets('a failed next page says so and Retry loads it', (t) async {
      final api = FakeAlertsApi(items: [for (var i = 0; i < 35; i++) row('r${i.toString().padLeft(2, '0')}', AlertType.applicationBackup, hoursAgo: 1 + i / 20, read: true)]);
      final c = await openAlerts(t, api);
      api.moreError = _net;
      await c.read(alertsProvider.notifier).loadMore();
      await t.pumpAndSettle();
      expect(c.read(alertsProvider).moreFailed, isTrue);
      api.moreError = null;
      await c.read(alertsProvider.notifier).loadMore();
      expect(c.read(alertsProvider).items.length, 35);
    });
  });

  group('the other space (UX 1.6)', () {
    testWidgets('the worker tab says how many are new in Hiring; the line opens the Switch sheet; Switch changes space', (t) async {
      final api = FakeAlertsApi(items: [
        row('a', AlertType.applicationBackup, read: true),
        row('e1', AlertType.applicationReceived, space: AlertSpace.employer, payload: {'job_id': 'p1'}),
        row('e2', AlertType.applicationReceived, space: AlertSpace.employer, payload: {'job_id': 'p1'}),
      ]);
      final c = await openAlerts(t, api);
      expect(find.text('2 new in Hiring'), findsOneWidget);
      await t.tap(find.text('2 new in Hiring'));
      await t.pumpAndSettle();
      expect(find.text('This is for your Hiring space'), findsOneWidget);
      expect(find.text('Switch to see it.'), findsOneWidget);
      await t.tap(btn('Not now'));
      await t.pumpAndSettle();
      expect(c.read(modeProvider), AppMode.seeker, reason: 'never switches by itself');
      await t.tap(find.text('2 new in Hiring'));
      await t.pumpAndSettle();
      await t.tap(btn('Switch'));
      await t.pumpAndSettle();
      expect(c.read(modeProvider), AppMode.employer);
    });

    testWidgets('the Me tab carries a dot while the other space has unread alerts', (t) async {
      final api = FakeAlertsApi(items: [row('e1', AlertType.applicationReceived, space: AlertSpace.employer, payload: {'job_id': 'p1'})]);
      await openAlerts(t, api);
      final h = t.ensureSemantics();
      expect(find.bySemanticsLabel(RegExp(r'^Me, 1 new in Hiring')), findsOneWidget);
      h.dispose();
    });

    testWidgets('no line when the other space has nothing new', (t) async {
      await openAlerts(t, FakeAlertsApi(items: [row('a', AlertType.applicationBackup)]));
      expect(find.textContaining('new in'), findsNothing);
    });
  });

  group('text at 200 percent and a long name', () {
    testWidgets('four mixed rows, the banner and Mark all read lay out without overflow', (t) async {
      final work = FakeWorkApi(apps: [testApp(bucket: MyBucket.confirmed, title: 'Wedding catering waiter and kitchen runner', employer: 'The Grand Heritage Hotel and Banquet Hall')]);
      final api = FakeAlertsApi(items: [
        row('a', AlertType.jobCancelled, payload: {'job_id': 'job-1', 'application_id': 'app-1', 'compensation_inr': 200}),
        row('b', AlertType.confirmAttendance, hoursAgo: 5, payload: {'job_id': 'job-1', 'application_id': 'app-1', 'kind': 'prompt'}),
        row('c', AlertType.applicationBackup, hoursAgo: 30, read: true),
        row('d', AlertType.sameDayRescue, hoursAgo: 31, payload: {'count': 2, 'day': '2026-11-22'}),
      ]);
      await openAlerts(t, api, work: work, textScale: 2.0, size: const Size(360, 800));
      expect(find.text('Job cancelled'), findsOneWidget);
      expect(find.text('Mark all read'), findsOneWidget);
      expect(find.text('New'), findsWidgets);
      expect(t.takeException(), isNull);
      // 48 dp tall buttons at any size.
      expect(t.getSize(btn('Mark all read')).height, greaterThanOrEqualTo(48));
    });
  });
}
