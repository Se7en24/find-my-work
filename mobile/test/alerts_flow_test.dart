import 'package:find_my_work/app/alerts_providers.dart';
import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/app/session.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/core/push_gateway.dart';
import 'package:find_my_work/data/alerts/alert_models.dart';
import 'package:find_my_work/data/alerts/alerts_store.dart';
import 'package:find_my_work/data/feed/feed_models.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/features/alerts/alert_sheets.dart';
import 'package:find_my_work/features/alerts/alert_target.dart';
import 'package:find_my_work/features/alerts/alerts_view.dart';
import 'package:find_my_work/features/alerts/still_coming_sheet.dart';
import 'package:find_my_work/features/employer/applicants_screen.dart';
import 'package:find_my_work/features/employer/attendance_screen.dart';
import 'package:find_my_work/features/seeker/booking_screen.dart';
import 'package:find_my_work/features/seeker/jobs_screen.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:find_my_work/widgets/fmw_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'alerts_screen_test.dart' show btn, openAlerts, row;
import 'helpers.dart';
import 'support/fake_alerts.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';
import 'support/work_helpers.dart';

/// Slice 5b-1 app side: tap-through, "Still coming?", the permission and
/// battery sheets, the denied banner, settings and the same-day strip.

Map<String, Object?> pay({String? kind}) => {'job_id': 'job-1', 'application_id': 'app-1', 'kind': ?kind};

/// The Alerts tab with the phone saying [push].
Future<ProviderContainer> openAlertsWithPush(
  WidgetTester t,
  FakeAlertsApi alerts,
  FakeWorkApi work,
  FakePushGateway push, {
  MemoryAlertPrefs? prefs,
  TestClock? clock,
  double textScale = 1.0,
  Size size = const Size(360, 1800),
}) async {
  final c = await pumpApp(
    t,
    alerts: alerts,
    work: work,
    push: push,
    alertPrefs: prefs,
    now: feedNow,
    clock: clock ?? TestClock(feedNow),
    textScale: textScale,
    size: size,
  );
  c.read(routerProvider).go(Routes.alerts);
  await t.pumpAndSettle();
  return c;
}

/// A worker applies to one job (K05, then K06 Send): the moment the app asks about alerts.
Future<void> applyOnce(
  WidgetTester t,
  FakePushGateway push,
  FakeAlertsApi alerts, {
  MemoryAlertPrefs? prefs,
  double textScale = 1.0,
  Size size = const Size(360, 1800),
}) async {
  final job = testFeedJob(id: 'job-1', title: 'Wedding waiter', startHours: 27, spots: 2, backups: 1);
  final detail = JobDetail(
    job: job,
    description: 'Help serve guests.',
    requirements: '',
    neededCount: 2,
    backupCount: 1,
    jobStatus: 'open',
    applicationsOpen: true,
  );
  final feed = FakeFeedApi(jobs: testFeedJobs(6))..details['job-1'] = detail;
  final c = await pumpApp(
    t,
    feed: feed,
    work: FakeWorkApi(),
    alerts: alerts,
    push: push,
    alertPrefs: prefs ?? MemoryAlertPrefs(),
    now: feedNow,
    clock: TestClock(feedNow),
    textScale: textScale,
    size: size,
  );
  c.read(routerProvider).push(Routes.jobDetailPath('job-1'), extra: job);
  await t.pumpAndSettle();
  await t.tap(btn('Apply'));
  await t.pumpAndSettle();
  await t.tap(btn('Send application'));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAnekFont);

  group('where a tap goes (UX 1.5), the whole table', () {
    AlertTarget go(
      AlertType type, {
      AlertSpace space = AlertSpace.seeker,
      Map<String, Object?>? payload,
      String? Function(String)? rec,
    }) => alertTarget(row('x', type, space: space, payload: payload ?? pay()), recordApplication: rec);

    test('worker space', () {
      expect(go(AlertType.applicationAccepted).path, '/booking/app-1');
      expect(go(AlertType.applicationBackup).path, '/booking/app-1');
      expect(go(AlertType.backupPromoted).path, '/booking/app-1');
      expect(go(AlertType.workerUnaccepted).path, '/booking/app-1');
      expect(go(AlertType.jobCancelled).path, '/booking/app-1');
      expect(go(AlertType.jobReminder).path, '/booking/app-1');
      expect(go(AlertType.confirmAttendance, payload: pay(kind: 'late')).sheet, isNull);
      expect(go(AlertType.confirmAttendance, payload: pay(kind: 'prompt')).sheet, AlertSheet.stillComing);
      expect(go(AlertType.confirmAttendance, payload: pay(kind: 'nudge')).sheet, AlertSheet.stillComing);
      final rejected = go(AlertType.applicationRejected);
      expect((rejected.path, rejected.myJobsChip, rejected.tab), ('/my-jobs', MyBucket.closed, true));
      expect(go(AlertType.sameDayRescue, payload: {'count': 2, 'day': '2026-11-22'}).path, '/jobs');
      expect(go(AlertType.compensationPaidPrompt, payload: {'record_id': 'rec-1'}, rec: (r) => 'app-9').path, '/booking/app-9');
      expect(go(AlertType.compensationOwed, payload: {'record_id': 'rec-1'}).path, '/my-jobs', reason: 'record not in the loaded list');
      expect(go(AlertType.applicationAccepted, payload: {}).path, '/my-jobs', reason: 'no application: the nearest list');
    });

    test('employer space', () {
      const e = AlertSpace.employer;
      expect(go(AlertType.applicationReceived, space: e, payload: {'job_id': 'p1'}).path, '/posts/p1/applicants');
      expect(go(AlertType.applicationWithdrawn, space: e, payload: {'job_id': 'p1'}).path, '/posts/p1/applicants');
      expect(go(AlertType.workerUnconfirmed, space: e, payload: {'job_id': 'p1'}).path, '/posts/p1/applicants');
      expect(go(AlertType.markAttendanceReminder, space: e, payload: {'job_id': 'p1', 'n': 1}).path, '/posts/p1/attendance');
      expect(go(AlertType.jobAutoCompleted, space: e, payload: {'job_id': 'p1'}).path, '/posts/p1');
      expect(go(AlertType.jobHeld, space: e, payload: {'job_id': 'p1'}).path, '/posts/p1');
      expect(go(AlertType.jobRemoved, space: e, payload: {'job_id': 'p1'}).path, '/posts/p1');
      expect(go(AlertType.compensationReceived, space: e, payload: {'record_id': 'r'}).path, '/employer/owed');
      for (final t in [
        AlertType.employerApproved,
        AlertType.employerRefused,
        AlertType.employerCallMissed,
        AlertType.hiringPaused,
        AlertType.hiringResumed,
      ]) {
        final target = go(t, space: e, payload: {'kind': 'new'});
        expect((target.path, target.tab), ('/posts', true), reason: t.name);
      }
    });
  });

  group('tap-through on screen', () {
    testWidgets('a confirmed alert opens that booking', (t) async {
      final work = FakeWorkApi(apps: [testApp(bucket: MyBucket.confirmed)]);
      await openAlerts(t, FakeAlertsApi(items: [row('a', AlertType.applicationAccepted)]), work: work);
      await t.tap(find.text('You are confirmed'));
      await t.pumpAndSettle();
      expect(find.byType(BookingScreen), findsOneWidget);
      expect(find.text('My booking'), findsOneWidget);
    });

    testWidgets('"Not selected" opens My Jobs on the Closed chip', (t) async {
      final work = FakeWorkApi(
        apps: [
          testApp(bucket: MyBucket.closed),
          testApp(id: 'app-2', jobId: 'job-2', title: 'Other job', bucket: MyBucket.pending),
        ],
      );
      await openAlerts(t, FakeAlertsApi(items: [row('a', AlertType.applicationRejected)]), work: work);
      await t.tap(find.text('Not selected'));
      await t.pumpAndSettle();
      expect(t.widget<FmwFilterChip>(find.widgetWithText(FmwFilterChip, 'Closed')).selected, isTrue);
    });

    testWidgets('a same-day alert opens the Jobs tab', (t) async {
      final api = FakeAlertsApi(items: [row('a', AlertType.sameDayRescue, payload: {'count': 2, 'day': '2026-11-22'})]);
      await openAlerts(t, api);
      expect(find.text('Same-day work'), findsOneWidget);
      expect(find.text('2 jobs are open today near you.'), findsOneWidget);
      await t.tap(find.text('Same-day work'));
      await t.pumpAndSettle();
      expect(find.byType(JobsScreen), findsOneWidget);
    });

    testWidgets('none open: the in-app note, no promise of a message', (t) async {
      final api = FakeAlertsApi(items: [row('a', AlertType.sameDayRescue, payload: {'count': 0, 'day': '2026-11-22'})]);
      await openAlerts(t, api);
      expect(find.text('No jobs are open today yet. Check Jobs later.'), findsOneWidget);
    });

    testWidgets('employer: applicants, attendance and the approval result', (t) async {
      final posts = FakeEmployerJobs(posts: [testPost(id: 'job-1')]);
      final api = FakeAlertsApi(
        items: [
          row('a', AlertType.applicationReceived, space: AlertSpace.employer, payload: {'job_id': 'job-1', 'application_id': 'app-1'}),
          row('b', AlertType.markAttendanceReminder, space: AlertSpace.employer, hoursAgo: 4, payload: {'job_id': 'job-1', 'n': 1}),
          row('c', AlertType.employerApproved, space: AlertSpace.employer, hoursAgo: 6, payload: {'kind': 'new'}),
        ],
      );
      await openAlerts(t, api, mode: AppMode.employer, posts: posts);
      expect(find.text('You are approved'), findsOneWidget);
      await t.tap(find.text('New applicant'));
      await t.pumpAndSettle();
      expect(find.byType(ApplicantsScreen), findsOneWidget);
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await t.pumpAndSettle();
      await t.tap(find.text('Did everyone come?'));
      await t.pumpAndSettle();
      expect(find.byType(AttendanceScreen), findsOneWidget);
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await t.pumpAndSettle();
      await t.tap(find.text('You are approved'));
      await t.pumpAndSettle();
      expect(find.byType(AlertsView), findsNothing, reason: 'it moved to My Posts');
    });

    testWidgets('an own post that is gone: the nearest list and one line', (t) async {
      final posts = FakeEmployerJobs(posts: [testPost(id: 'other')]);
      final api = FakeAlertsApi(items: [row('a', AlertType.applicationReceived, space: AlertSpace.employer, payload: {'job_id': 'gone'})]);
      await openAlerts(t, api, mode: AppMode.employer, posts: posts);
      await t.tap(find.text('New applicant'));
      await t.pumpAndSettle();
      expect(find.text('That job is no longer available.'), findsOneWidget);
      expect(find.byType(ApplicantsScreen), findsNothing);
    });
  });

  group('K16 "Still coming?" (UX 5.2)', () {
    FakeWorkApi comingWork({bool canConfirm = true, DateTime? confirmedAt}) => FakeWorkApi(
      apps: [testApp(bucket: MyBucket.confirmed, startHours: 40, canConfirm: canConfirm, confirmedAt: confirmedAt, flagAt: feedAt(22))],
    );

    FakeAlertsApi prompt() => FakeAlertsApi(items: [row('a', AlertType.confirmAttendance, payload: pay(kind: 'prompt'))]);

    Finder yes() => find.descendant(of: find.byType(StillComingSheet), matching: find.widgetWithText(FmwButton, "Yes, I'm coming"));

    testWidgets('the alert opens the sheet over the booking, with the job, the early line and the answer-by line', (t) async {
      await openAlerts(t, prompt(), work: comingWork());
      await t.tap(find.text('Still coming?').first);
      await t.pumpAndSettle();
      expect(find.byType(StillComingSheet), findsOneWidget);
      expect(find.byType(BookingScreen), findsOneWidget);
      expect(find.textContaining('Tea stall helper, '), findsWidgets);
      expect(find.textContaining('Cancel before'), findsOneWidget);
      expect(find.textContaining('to count as early.'), findsOneWidget);
      expect(find.textContaining('If we do not hear, the employer may use a backup.'), findsOneWidget);
      expect(find.textContaining('penalty'), findsNothing);
      expect(find.textContaining('Alerts are off'), findsNothing, reason: 'alerts are on');
    });

    testWidgets('Yes saves the answer with the same call as the booking button, closes and says thanks', (t) async {
      final work = comingWork();
      await openAlerts(t, prompt(), work: work);
      await t.tap(find.text('Still coming?').first);
      await t.pumpAndSettle();
      await t.tap(yes());
      await t.pumpAndSettle();
      expect(work.calls.where((c) => c == 'confirm').length, 1);
      expect(find.byType(StillComingSheet), findsNothing);
      expect(find.text('Thanks. Your answer is saved.'), findsOneWidget);
    });

    testWidgets('I cannot come opens the cancel flow', (t) async {
      await openAlerts(t, prompt(), work: comingWork());
      await t.tap(find.text('Still coming?').first);
      await t.pumpAndSettle();
      await t.tap(btn('I cannot come'));
      await t.pumpAndSettle();
      expect(find.byType(StillComingSheet), findsNothing);
      expect(find.text('Cancel your booking?'), findsOneWidget);
    });

    testWidgets('already answered: the booking shows the answer and no question', (t) async {
      await openAlerts(t, prompt(), work: comingWork(canConfirm: false, confirmedAt: feedNow));
      await t.tap(find.text('Still coming?').first);
      await t.pumpAndSettle();
      expect(find.byType(BookingScreen), findsOneWidget);
      expect(find.byType(StillComingSheet), findsNothing);
    });

    testWidgets('a network failure keeps the sheet open with a plain line', (t) async {
      final work = comingWork()..confirmError = const ApiError(ApiErrorCode.network);
      await openAlerts(t, prompt(), work: work);
      await t.tap(find.text('Still coming?').first);
      await t.pumpAndSettle();
      await t.tap(yes());
      await t.pumpAndSettle();
      expect(find.byType(StillComingSheet), findsOneWidget);
      expect(find.textContaining('No internet'), findsWidgets);
    });

    testWidgets('without a flag time from the server there is no deadline line', (t) async {
      final work = FakeWorkApi(apps: [testApp(bucket: MyBucket.confirmed, startHours: 40, canConfirm: true)]);
      await openAlerts(t, prompt(), work: work);
      await t.tap(find.text('Still coming?').first);
      await t.pumpAndSettle();
      expect(find.textContaining('Please answer by'), findsNothing);
      expect(find.textContaining('Cancel before'), findsOneWidget);
    });

    testWidgets('alerts off: the one extra line with the flag time', (t) async {
      final push = FakePushGateway(state: PushPermission.denied, askAgain: false);
      await openAlertsWithPush(t, prompt(), comingWork(), push);
      await t.tap(find.text('Still coming?').first);
      await t.pumpAndSettle();
      expect(find.textContaining('Alerts are off, so open the app before'), findsOneWidget);
    });

    testWidgets('at 200 percent the sheet scrolls and the buttons stack at full width', (t) async {
      await openAlerts(t, prompt(), work: comingWork(), textScale: 2.0, size: const Size(360, 800));
      await t.tap(find.text('Still coming?').first);
      await t.pumpAndSettle();
      expect(find.byType(StillComingSheet), findsOneWidget);
      expect(t.takeException(), isNull);
      expect(t.getSize(yes()).width, greaterThan(300));
      expect(t.getSize(yes()).height, greaterThanOrEqualTo(48));
    });
  });

  group('asking about alerts (UX 2.1, 2.2)', () {
    testWidgets('never at launch or in the Alerts tab', (t) async {
      final push = FakePushGateway(state: PushPermission.notAsked);
      await openAlertsWithPush(t, FakeAlertsApi(), FakeWorkApi(), push);
      expect(find.text('Get alerts about your jobs'), findsNothing);
      expect(push.requests, 0);
    });

    testWidgets('after the first Apply: our sheet first; Allow opens the system dialog once and registers the phone', (t) async {
      final push = FakePushGateway(state: PushPermission.notAsked);
      final api = FakeAlertsApi();
      await applyOnce(t, push, api);
      expect(find.text('Get alerts about your jobs'), findsOneWidget);
      expect(find.text('We will tell you when an employer replies, and before a job starts.'), findsOneWidget);
      expect(push.requests, 0, reason: 'the system dialog is not spent yet');
      await t.tap(btn('Allow alerts'));
      await t.pumpAndSettle();
      expect(push.requests, 1);
      expect(api.registered.single.token, 'fake-token-0001-for-tests');
      expect(api.registered.single.platform, 'android');
    });

    testWidgets('Not now closes it; there is one more chance at the next Apply, then never', (t) async {
      final push = FakePushGateway(state: PushPermission.notAsked);
      final prefs = MemoryAlertPrefs();
      await applyOnce(t, push, FakeAlertsApi(), prefs: prefs);
      await t.tap(btn('Not now'));
      await t.pumpAndSettle();
      expect(push.requests, 0);
      expect(await prefs.get('u1', 'perm_asks'), 1);
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump(const Duration(milliseconds: 10));
      await applyOnce(t, push, FakeAlertsApi(), prefs: prefs);
      expect(find.text('Get alerts about your jobs'), findsOneWidget);
      await t.tap(btn('Not now'));
      await t.pumpAndSettle();
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump(const Duration(milliseconds: 10));
      await applyOnce(t, push, FakeAlertsApi(), prefs: prefs);
      expect(find.text('Get alerts about your jobs'), findsNothing);
      expect(push.requests, 0);
    });

    testWidgets('refused in the system dialog: one calm line and the in-app list is unchanged', (t) async {
      final push = FakePushGateway(state: PushPermission.notAsked, answerOnRequest: PushPermission.denied);
      await applyOnce(t, push, FakeAlertsApi());
      await t.tap(btn('Allow alerts'));
      await t.pumpAndSettle();
      expect(find.text('Alerts are off. You can still see everything in the Alerts tab.'), findsOneWidget);
      expect(push.requests, 1);
    });

    testWidgets('employer: the waiting screen after "Send for checking" asks, in the employer words', (t) async {
      final push = FakePushGateway(state: PushPermission.notAsked);
      final backend = FakeBackend(
        me: testMe(
          mode: AppMode.employer,
          employer: const EmployerSummary(
            businessName: 'Hotel Anand',
            type: EmployerType.restaurant,
            areaId: 1,
            displayLabel: 'Hotel Anand',
            approval: EmployerApproval(required: true, state: ApprovalState.waiting, canPost: false),
          ),
        ),
      );
      final c = await pumpApp(
        t,
        mode: AppMode.employer,
        backend: backend,
        push: push,
        now: feedNow,
        clock: TestClock(feedNow),
        size: const Size(360, 1800),
      );
      c.read(routerProvider).go(Routes.approvalSent);
      await t.pumpAndSettle();
      expect(find.text('Get alerts about your jobs'), findsOneWidget);
      expect(find.text('We will tell you when our team has checked your details, and when workers reply.'), findsOneWidget);
      expect(find.text('We will also post the result in Alerts.'), findsWidgets);
    });

    testWidgets('alerts already on: no sheet at all', (t) async {
      await applyOnce(t, FakePushGateway(), FakeAlertsApi());
      expect(find.text('Get alerts about your jobs'), findsNothing);
    });

    testWidgets('the sheet stacks its buttons at 200 percent', (t) async {
      final push = FakePushGateway(state: PushPermission.notAsked);
      await applyOnce(t, push, FakeAlertsApi(), textScale: 2.0, size: const Size(360, 800));
      expect(find.text('Get alerts about your jobs'), findsOneWidget);
      expect(t.takeException(), isNull);
      expect(t.getSize(btn('Allow alerts')).width, greaterThan(300));
    });
  });

  group('alerts off: the banner and the settings rows (UX 2.3, 2.4)', () {
    testWidgets('banner on the Alerts tab with Turn on alerts; the list still shows', (t) async {
      final push = FakePushGateway(state: PushPermission.denied, askAgain: false);
      final api = FakeAlertsApi(items: [row('a', AlertType.applicationBackup)]);
      await openAlertsWithPush(t, api, FakeWorkApi(apps: [testApp(bucket: MyBucket.standby)]), push);
      expect(find.text('Alerts are off on this phone.'), findsOneWidget);
      expect(find.text('You can still see everything here. Open the app before your jobs to check.'), findsOneWidget);
      expect(find.byType(AlertTile), findsOneWidget);
      await t.tap(btn('Turn on alerts'));
      await t.pumpAndSettle();
      expect(push.settingsOpened, 1, reason: 'the dialog cannot show again, so the phone settings open');
    });

    testWidgets('where the system dialog can still show, the banner opens it', (t) async {
      final push = FakePushGateway(state: PushPermission.notAsked);
      await openAlertsWithPush(t, FakeAlertsApi(), FakeWorkApi(), push);
      await t.tap(btn('Turn on alerts'));
      await t.pumpAndSettle();
      expect(push.requests, 1);
      expect(find.text('Alerts are off on this phone.'), findsNothing, reason: 'it follows the phone');
    });

    testWidgets('closing the banner keeps it hidden for seven days', (t) async {
      final push = FakePushGateway(state: PushPermission.denied, askAgain: false);
      final prefs = MemoryAlertPrefs();
      final c = await openAlertsWithPush(t, FakeAlertsApi(), FakeWorkApi(), push, prefs: prefs);
      await c.read(pushProvider.notifier).hideBanner();
      await t.pumpAndSettle();
      expect(find.text('Alerts are off on this phone.'), findsNothing);
      final until = await prefs.get('u1', 'banner_hidden_until') as int;
      expect(DateTime.fromMillisecondsSinceEpoch(until).difference(feedNow).inDays, 7);
      final inside = await openAlertsWithPush(t, FakeAlertsApi(), FakeWorkApi(), push, prefs: prefs);
      expect(inside.read(pushProvider).bannerHidden, isTrue);
      final later = await openAlertsWithPush(
        t,
        FakeAlertsApi(),
        FakeWorkApi(),
        push,
        prefs: prefs,
        clock: TestClock(feedNow.add(const Duration(days: 8))),
      );
      expect(later.read(pushProvider).bannerHidden, isFalse);
    });

    testWidgets('turned on in the phone settings: the banner goes on return, no restart', (t) async {
      final push = FakePushGateway(state: PushPermission.denied, askAgain: false);
      final c = await openAlertsWithPush(t, FakeAlertsApi(), FakeWorkApi(), push);
      expect(find.text('Alerts are off on this phone.'), findsOneWidget);
      push.state = PushPermission.granted;
      await c.read(pushProvider.notifier).refreshPermission();
      await t.pumpAndSettle();
      expect(find.text('Alerts are off on this phone.'), findsNothing);
    });

    testWidgets('banner at 200 percent: the button is full width under the words', (t) async {
      final push = FakePushGateway(state: PushPermission.denied, askAgain: false);
      await openAlertsWithPush(t, FakeAlertsApi(), FakeWorkApi(), push, textScale: 2.0, size: const Size(360, 800));
      expect(t.takeException(), isNull);
      expect(t.getSize(btn('Turn on alerts')).width, greaterThan(250));
    });

    testWidgets('settings: state word, the details switch sent as p_show_details, the battery row', (t) async {
      final push = FakePushGateway(battery: true);
      final api = FakeAlertsApi();
      final c = await openAlertsWithPush(t, api, FakeWorkApi(), push);
      c.read(routerProvider).push(Routes.alertSettings);
      await t.pumpAndSettle();
      expect(find.text('Alerts on this phone'), findsOneWidget);
      expect(find.text('On'), findsOneWidget);
      expect(find.text('Show job details in alerts'), findsOneWidget);
      expect(find.text("Turn off to show only 'You have a new alert' on the lock screen."), findsOneWidget);
      expect(find.text('Make sure alerts arrive'), findsOneWidget);
      expect(t.widget<Switch>(find.byType(Switch)).value, isTrue, reason: 'on by default');
      await t.tap(find.byType(Switch));
      await t.pumpAndSettle();
      expect(api.registered.last.showDetails, isFalse);
      expect(find.textContaining('Alerts now say: Find My Work. You have a new alert.'), findsOneWidget);
      expect(c.read(pushProvider).showDetails, isFalse);
    });

    testWidgets('settings: a failed save puts the switch back', (t) async {
      final api = FakeAlertsApi();
      final c = await openAlertsWithPush(t, api, FakeWorkApi(), FakePushGateway());
      c.read(routerProvider).push(Routes.alertSettings);
      await t.pumpAndSettle();
      api.registerError = const ApiError(ApiErrorCode.network);
      await t.tap(find.byType(Switch));
      await t.pumpAndSettle();
      expect(t.widget<Switch>(find.byType(Switch)).value, isTrue);
      expect(find.text('Could not save. Try again.'), findsOneWidget);
    });

    testWidgets('settings: Off, no battery row off Android, and the row opens the phone settings', (t) async {
      final push = FakePushGateway(state: PushPermission.denied, askAgain: false);
      final c = await openAlertsWithPush(t, FakeAlertsApi(), FakeWorkApi(), push);
      c.read(routerProvider).push(Routes.alertSettings);
      await t.pumpAndSettle();
      expect(find.text('Off'), findsOneWidget);
      expect(find.text('Make sure alerts arrive'), findsNothing);
      await t.tap(find.text('Alerts on this phone'));
      await t.pumpAndSettle();
      expect(push.settingsOpened, 1);
    });

    testWidgets('a build with no push at all (before 5b-2): no banner, no way to turn alerts on, the list still works', (t) async {
      final push = FakePushGateway(state: PushPermission.denied, askAgain: false, available: false);
      final c = await openAlertsWithPush(t, FakeAlertsApi(items: [row('a', AlertType.applicationBackup)]), FakeWorkApi(), push);
      expect(find.text('Alerts are off on this phone.'), findsNothing);
      expect(find.byType(AlertTile), findsOneWidget);
      c.read(routerProvider).push(Routes.alertSettings);
      await t.pumpAndSettle();
      expect(find.text('Alerts on this phone'), findsNothing);
      expect(find.text('Show job details in alerts'), findsOneWidget);
    });

    testWidgets('the Me tab Settings row opens it', (t) async {
      final c = await pumpApp(t, alerts: FakeAlertsApi(), now: feedNow, clock: TestClock(feedNow));
      c.read(routerProvider).go(Routes.me);
      await t.pumpAndSettle();
      await t.tap(find.text('Settings'));
      await t.pumpAndSettle();
      expect(find.text('Show job details in alerts'), findsOneWidget);
    });
  });

  group('the battery guide (UX 2.5)', () {
    Future<ProviderContainer> openBooking(
      WidgetTester t,
      FakePushGateway push, {
      double textScale = 1.0,
      Size size = const Size(360, 1800),
    }) async {
      final c = await pumpWork(
        t,
        work: FakeWorkApi(apps: [testApp(bucket: MyBucket.confirmed, confirmedAt: feedNow, contactAllowed: true)]),
        push: push,
        textScale: textScale,
        size: size,
      );
      c.read(routerProvider).push(Routes.bookingPath('app-1'));
      await t.pumpAndSettle();
      return c;
    }

    testWidgets('shown once on the first confirmed booking, generic, not alongside the permission ask', (t) async {
      final push = FakePushGateway(battery: true);
      await openBooking(t, push);
      expect(find.text('Make sure alerts arrive'), findsOneWidget);
      expect(find.text('Some phones stop apps to save battery. Then alerts come late. You can stop that for Find My Work.'), findsOneWidget);
      expect(find.text('1. Open Settings, then Apps, then Find My Work.'), findsOneWidget);
      expect(find.text('2. Tap Battery.'), findsOneWidget);
      expect(find.text("3. Choose Unrestricted, or Don't optimise."), findsOneWidget);
      expect(find.text('Menus look different on each phone.'), findsOneWidget);
      expect(find.text('Get alerts about your jobs'), findsNothing);
      await t.tap(btn('Open settings'));
      await t.pumpAndSettle();
      expect(push.batteryOpened, 1);
      expect(find.text('Make sure alerts arrive'), findsNothing);
    });

    testWidgets('Not now also marks it seen: the next confirmed booking does not show it', (t) async {
      final c = await openBooking(t, FakePushGateway(battery: true));
      await t.tap(btn('Not now'));
      await t.pumpAndSettle();
      t.state<NavigatorState>(find.byType(Navigator).first).pop();
      await t.pumpAndSettle();
      c.read(routerProvider).push(Routes.bookingPath('app-1'));
      await t.pumpAndSettle();
      expect(find.text('Make sure alerts arrive'), findsNothing);
    });

    testWidgets('not shown on a phone without the battery problem (not Android)', (t) async {
      await openBooking(t, FakePushGateway());
      expect(find.text('Make sure alerts arrive'), findsNothing);
    });

    testWidgets('the sheet scrolls at 200 percent with stacked full-width buttons', (t) async {
      await openBooking(t, FakePushGateway(battery: true), textScale: 2.0, size: const Size(360, 800));
      expect(find.text('Make sure alerts arrive'), findsOneWidget);
      expect(t.takeException(), isNull);
      expect(t.getSize(btn('Open settings')).width, greaterThan(300));
    });

    testWidgets('the Settings row opens it again at any time', (t) async {
      final c = await openAlertsWithPush(t, FakeAlertsApi(), FakeWorkApi(), FakePushGateway(battery: true));
      c.read(routerProvider).push(Routes.alertSettings);
      await t.pumpAndSettle();
      await t.tap(find.text('Make sure alerts arrive'));
      await t.pumpAndSettle();
      expect(find.byType(BatteryGuideSheet), findsOneWidget);
    });
  });

  group('same-day work (UX 5.4)', () {
    FakeAlertsApi window({List<RescueJob> jobs = const []}) => FakeAlertsApi()..rescueState = RescueState(day: '2026-11-22', jobs: jobs);

    testWidgets('a window with no jobs: the note on the Jobs tab, Hide, Undo', (t) async {
      final c = await pumpWork(t, alerts: window(), feed: FakeFeedApi(jobs: testFeedJobs(3)));
      c.read(routerProvider).go(Routes.jobs);
      await t.pumpAndSettle();
      expect(find.text('Same-day work for you'), findsOneWidget);
      expect(find.text('No jobs are open today yet. Check Jobs later.'), findsOneWidget);
      await t.tap(find.widgetWithText(FmwButton, 'Hide'));
      await t.pumpAndSettle();
      expect(find.text('No jobs are open today yet. Check Jobs later.'), findsNothing);
      expect(find.text('Hidden.'), findsOneWidget);
      await t.tap(find.text('Undo'));
      await t.pumpAndSettle();
      expect(find.text('No jobs are open today yet. Check Jobs later.'), findsOneWidget);
    });

    testWidgets('no window: nothing at all', (t) async {
      final c = await pumpWork(t, feed: FakeFeedApi(jobs: testFeedJobs(3)));
      c.read(routerProvider).go(Routes.jobs);
      await t.pumpAndSettle();
      expect(find.text('Same-day work for you'), findsNothing);
    });

    testWidgets('Hide goes to the server (hide_rescue) and Undo takes it back; a window the server says is hidden shows no strip', (t) async {
      final api = window();
      final c = await pumpWork(t, alerts: api, feed: FakeFeedApi(jobs: testFeedJobs(3)));
      c.read(routerProvider).go(Routes.jobs);
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FmwButton, 'Hide'));
      await t.pumpAndSettle();
      expect(api.hideCalls, [true]);
      expect(find.text('No jobs are open today yet. Check Jobs later.'), findsNothing);
      await t.tap(find.text('Undo'));
      await t.pumpAndSettle();
      expect(api.hideCalls, [true, false]);
      expect(find.text('No jobs are open today yet. Check Jobs later.'), findsOneWidget);
      // A new start: the server still says hidden, so the strip stays away on every phone.
      api.rescueState = const RescueState(day: '2026-11-22', hidden: true);
      final c2 = await pumpWork(t, alerts: api, feed: FakeFeedApi(jobs: testFeedJobs(3)));
      c2.read(routerProvider).go(Routes.jobs);
      await t.pumpAndSettle();
      expect(find.text('No jobs are open today yet. Check Jobs later.'), findsNothing);
    });

    testWidgets('a failed hide leaves the strip as the server says', (t) async {
      final api = window()..hideError = const ApiError(ApiErrorCode.network);
      final c = await pumpWork(t, alerts: api, feed: FakeFeedApi(jobs: testFeedJobs(3)));
      c.read(routerProvider).go(Routes.jobs);
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FmwButton, 'Hide'));
      await t.pumpAndSettle();
      expect(find.text('No jobs are open today yet. Check Jobs later.'), findsOneWidget);
    });

    testWidgets('a cancelled booking: how many are open, none yet, or the plain line without a window', (t) async {
      final work = FakeWorkApi(
        apps: [
          testApp(
            bucket: MyBucket.closed,
            status: AppStatus.jobCancelled,
            closedReason: ClosedReason.jobCancelled,
            rescueDay: '2026-11-22',
            wasBooked: true,
          ),
        ],
      );
      final job = RescueJob(jobId: 'j9', title: 'Dish washer', startAt: feedAt(3));
      final c = await pumpWork(t, work: work, alerts: window(jobs: [job, job]));
      c.read(routerProvider).push(Routes.bookingPath('app-1'));
      await t.pumpAndSettle();
      expect(find.text('2 jobs are open today. They show first in your Jobs tab.'), findsOneWidget);
      final c2 = await pumpWork(t, work: work, alerts: window());
      c2.read(routerProvider).push(Routes.bookingPath('app-1'));
      await t.pumpAndSettle();
      expect(find.text('No jobs are open today yet. Check Jobs later.'), findsOneWidget);
      final c3 = await pumpWork(t, work: work, alerts: FakeAlertsApi());
      c3.read(routerProvider).push(Routes.bookingPath('app-1'));
      await t.pumpAndSettle();
      expect(find.text('If jobs are open today, they show first in your Jobs tab.'), findsOneWidget);
    });
  });

  group('the phone and the account', () {
    testWidgets('signed in with alerts on: the device is registered once, with the switch', (t) async {
      final api = FakeAlertsApi();
      await openAlertsWithPush(t, api, FakeWorkApi(), FakePushGateway());
      expect(api.registered.length, 1);
      expect(api.registered.single.showDetails, isTrue);
      expect(api.registered.single.version, '1.0.0+1');
    });

    testWidgets('a renewed token is sent again; the same token is not', (t) async {
      final api = FakeAlertsApi();
      final push = FakePushGateway();
      await openAlertsWithPush(t, api, FakeWorkApi(), push);
      push.renewToken('fake-token-0002-for-tests');
      await t.pumpAndSettle();
      expect(api.registered.map((r) => r.token), ['fake-token-0001-for-tests', 'fake-token-0002-for-tests']);
    });

    testWidgets('no token is sent while alerts are off', (t) async {
      final api = FakeAlertsApi();
      await openAlertsWithPush(t, api, FakeWorkApi(), FakePushGateway(state: PushPermission.denied, askAgain: false));
      expect(api.registered, isEmpty);
    });

    testWidgets('log out removes this phone for this person and clears the saved list', (t) async {
      final api = FakeAlertsApi(items: [row('a', AlertType.applicationBackup)]);
      final cache = MemoryAlertsCache();
      final c = await openAlerts(t, api, cache: cache);
      expect(await cache.read('u1', AlertSpace.seeker), isNotNull);
      c.read(routerProvider).go(Routes.me);
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Log out'));
      await t.tap(find.text('Log out'));
      await t.pumpAndSettle();
      await t.tap(find.text('Log out').last);
      await t.pumpAndSettle();
      expect(api.unregistered, ['fake-token-0001-for-tests']);
      expect(await cache.read('u1', AlertSpace.seeker), isNull);
    });

    testWidgets('log out removes the phone even when alerts were turned off since', (t) async {
      final api = FakeAlertsApi();
      final push = FakePushGateway(state: PushPermission.denied, askAgain: false);
      final c = await openAlertsWithPush(t, api, FakeWorkApi(), push);
      expect(api.registered, isEmpty, reason: 'not sent while alerts are off');
      await c.read(sessionProvider.notifier).logout();
      await t.pumpAndSettle();
      expect(api.unregistered, ['fake-token-0001-for-tests']);
    });

    testWidgets('log out also forgets the seen marks and alert settings on this phone (L-7)', (t) async {
      final api = FakeAlertsApi();
      final c = await openAlerts(t, api);
      final prefs = c.read(alertPrefsProvider);
      final seen = c.read(seenFlagsProvider);
      await prefs.set('u1', 'show_details', true);
      await seen.mark('u1', 'some_job');
      await c.read(sessionProvider.notifier).logout();
      await t.pumpAndSettle();
      expect(await prefs.get('u1', 'show_details'), isNull);
      expect(await seen.seen('u1', 'some_job'), isFalse);
    });

    testWidgets('a reader gets one polite announcement for a new alert while the tab is open', (t) async {
      final api = FakeAlertsApi(items: [row('a', AlertType.applicationBackup, read: true)]);
      final c = await openAlerts(t, api);
      api.items = [row('n', AlertType.applicationAccepted, hoursAgo: 0.1), ...api.items];
      final h = t.ensureSemantics();
      await c.read(alertsProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('New alert: You are confirmed'), findsOneWidget);
      h.dispose();
    });
  });
}
