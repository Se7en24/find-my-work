import 'dart:convert';
import 'dart:io';

import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/feed/feed_models.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/safety/safety_api.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/features/safety/report_sheet.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:find_my_work/widgets/fmw_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fake_safety.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';
import 'support/work_helpers.dart';

/// Slice 7 round 1, app side (D33): Report and Block in a top-bar menu only, the report sheet, the block
/// sheet with the D33 #9 cost, the Blocked people list, and the slice 6 Report buttons switched on.

Finder btn(String label) => find.widgetWithText(FmwButton, label);
Finder sheetBtn(String label) => find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(FmwButton, label));
Finder menuButton() => find.byWidgetPredicate((w) => w is PopupMenuButton);

FakeBackend backend({bool on = true, AppMode mode = AppMode.seeker}) => FakeBackend(me: testMe(mode: mode))..safetyOn = on;

JobDetail detail({String? employerId = 'emp-1', String id = 'job-1'}) => JobDetail(
  job: testFeedJob(id: id, title: 'Wedding waiter', startHours: 30),
  description: 'Help serve guests.',
  requirements: '',
  neededCount: 2,
  backupCount: 1,
  jobStatus: 'open',
  applicationsOpen: true,
  employerId: employerId,
);

Future<ProviderContainer> openJob(
  WidgetTester t, {
  bool on = true,
  String? employerId = 'emp-1',
  FakeSafetyApi? safety,
  FakeWorkApi? work,
  double scale = 1.0,
  Size size = const Size(360, 1800),
}) async {
  final d = detail(employerId: employerId);
  final feed = FakeFeedApi(jobs: testFeedJobs(3))..details[d.job.id] = d;
  final c = await pumpWork(t, feed: feed, work: work, backend: backend(on: on), safety: safety, textScale: scale, size: size);
  c.read(routerProvider).push(Routes.jobDetailPath(d.job.id), extra: d.job);
  await t.pumpAndSettle();
  return c;
}

Future<void> openMenu(WidgetTester t) async {
  await t.tap(menuButton());
  await t.pumpAndSettle();
}

MyApplication done({bool contact = false}) => testApp(
  bucket: MyBucket.done,
  outcome: AttendanceOutcome.attended,
  startHours: -30,
  paidState: PaidState.none,
  canRate: true,
  rateUntil: feedAt(100),
  contactAllowed: contact,
  contactExpiresAt: feedAt(10),
  employerId: 'emp-1',
);

void main() {
  setUpAll(loadAnekFont);

  group('the menu is the only way in (UX 3.1)', () {
    testWidgets('K05: three dots with Report this job, Report this employer, Block this employer', (t) async {
      await openJob(t);
      expect(menuButton(), findsOneWidget);
      await openMenu(t);
      expect(find.text('Report this job'), findsOneWidget);
      expect(find.text('Report this employer'), findsOneWidget);
      expect(find.text('Block this employer'), findsOneWidget);
    });

    testWidgets('the menu button reads "More options for {title}" and is a 48 dp target', (t) async {
      await openJob(t);
      final h = t.ensureSemantics();
      expect(find.bySemanticsLabel('More options for Wedding waiter'), findsWidgets);
      h.dispose();
      expect(t.getSize(menuButton()).height, greaterThanOrEqualTo(48));
    });

    testWidgets('without the server\'s switches there is no menu at all', (t) async {
      await openJob(t, on: false);
      expect(menuButton(), findsNothing);
    });

    testWidgets('without the employer\'s id only the job can be reported', (t) async {
      await openJob(t, employerId: null);
      await openMenu(t);
      expect(find.text('Report this job'), findsOneWidget);
      expect(find.text('Report this employer'), findsNothing);
      expect(find.text('Block this employer'), findsNothing);
    });

    test('no swipe to block or report anywhere: no Dismissible in the safety code or the lists that carry the menu', () {
      for (final p in [
        'lib/features/safety',
        'lib/features/employer/applicants_screen.dart',
        'lib/features/seeker/my_jobs_screen.dart',
        'lib/features/seeker/jobs_screen.dart',
      ]) {
        final files = FileSystemEntity.isDirectorySync(p) ? Directory(p).listSync().whereType<File>().toList() : [File(p)];
        for (final f in files) {
          expect(f.readAsStringSync().contains('Dismissible'), isFalse, reason: f.path);
        }
      }
    });

    testWidgets('K09: the same menu from a booking', (t) async {
      final work = FakeWorkApi(apps: [testApp(bucket: MyBucket.confirmed, employerId: 'emp-1')]);
      final c = await pumpWork(t, work: work, backend: backend(), size: const Size(360, 1800));
      c.read(routerProvider).push(Routes.bookingPath('app-1'));
      await t.pumpAndSettle();
      await openMenu(t);
      expect(find.text('Report this job'), findsOneWidget);
      expect(find.text('Block this employer'), findsOneWidget);
    });
  });

  group('the Report sheet (UX 2.2)', () {
    Future<void> open(WidgetTester t, FakeSafetyApi safety, {double scale = 1.0, Size size = const Size(360, 1800)}) async {
      await openJob(t, safety: safety, scale: scale, size: size);
      await openMenu(t);
      await t.tap(find.text('Report this job'));
      await t.pumpAndSettle();
    }

    testWidgets('a worker sees six reasons, none chosen, Send off', (t) async {
      await open(t, FakeSafetyApi());
      expect(find.text('Pick the closest reason.'), findsOneWidget);
      for (final w in ['Looks like a scam', 'Asked for money', 'Not appropriate', 'Asks for someone under 18', 'Did not pay', 'Something else']) {
        expect(find.text(w), findsOneWidget, reason: w);
      }
      expect(t.widget<FmwButton>(sheetBtn('Send report')).onPressed, isNull);
    });

    testWidgets('a person target reads "Someone looks under 18"', (t) async {
      await openJob(t);
      await openMenu(t);
      await t.tap(find.text('Report this employer'));
      await t.pumpAndSettle();
      expect(find.text('Report this person'), findsOneWidget);
      expect(find.text('Someone looks under 18'), findsOneWidget);
    });

    testWidgets('Send passes the code and the note; the confirmation replaces the sheet and offers Block', (t) async {
      final safety = FakeSafetyApi();
      await open(t, safety);
      await t.tap(find.text('Asked for money'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'he wanted a deposit');
      await t.pump();
      await t.tap(sheetBtn('Send report'));
      await t.pumpAndSettle();
      expect(safety.reports.single, (type: ReportTarget.job, id: 'job-1', reason: ReportReason.feeAsked, note: 'he wanted a deposit'));
      expect(find.text('Thank you. We have your report.'), findsOneWidget);
      expect(find.text('We look at every report. We may not be able to tell you what we decide.'), findsOneWidget);
      expect(find.text('Block this employer too?'), findsOneWidget);
      expect(btn('Not now'), findsOneWidget);
      expect(find.textContaining('hold'), findsNothing, reason: 'no word about holds, counts or what happens next');
    });

    testWidgets('the note counts to 300, is limited to 300, and warns softly about a phone number', (t) async {
      await open(t, FakeSafetyApi());
      await t.enterText(find.byType(TextField), 'abc');
      await t.pump();
      expect(find.text('3 of 300'), findsOneWidget);
      expect(find.text('Please leave out phone numbers. We remove them.'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'x' * 400);
      await t.pump();
      expect(find.text('300 of 300'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'call 98765 43210 now');
      await t.pump();
      expect(find.text('That looks like a phone number. We will remove it.'), findsOneWidget);
      await t.tap(find.text('Something else'));
      await t.pump();
      expect(t.widget<FmwButton>(sheetBtn('Send report')).onPressed, isNotNull, reason: 'the warning never blocks sending');
    });

    for (final (name, error, line) in [
      ('rate limit', const ApiError(ApiErrorCode.rateLimited), 'You have sent many reports today. Try again tomorrow.'),
      ('offline', const ApiError(ApiErrorCode.network), 'No internet. Your details are still here. Connect and try again.'),
      ('server', const ApiError(ApiErrorCode.server), 'Something went wrong on our side. Your details are still here. Try again.'),
    ]) {
      testWidgets('$name: fixed copy, the reason and the note stay', (t) async {
        final safety = FakeSafetyApi()..reportError = error;
        await open(t, safety);
        await t.tap(find.text('Looks like a scam'));
        await t.enterText(find.byType(TextField), 'kept text');
        await t.pump();
        await t.tap(sheetBtn('Send report'));
        await t.pumpAndSettle();
        expect(find.text(line), findsOneWidget);
        expect(find.text('kept text'), findsOneWidget);
        expect(t.widget<FmwButton>(sheetBtn('Send report')).onPressed, isNotNull);
      });
    }

    testWidgets('Cancel closes without sending', (t) async {
      final safety = FakeSafetyApi();
      await open(t, safety);
      await t.tap(sheetBtn('Cancel'));
      await t.pumpAndSettle();
      expect(find.byType(ReportSheet), findsNothing);
      expect(safety.reports, isEmpty);
    });

    testWidgets('the confirmation\'s Block goes to the block sheet, not around it', (t) async {
      final safety = FakeSafetyApi();
      await open(t, safety);
      await t.tap(find.text('Something else'));
      await t.pump();
      await t.tap(sheetBtn('Send report'));
      await t.pumpAndSettle();
      await t.tap(sheetBtn('Block'));
      await t.pumpAndSettle();
      expect(find.text('Block Raju Motors?'), findsOneWidget);
      await t.tap(sheetBtn('Cancel'));
      await t.pumpAndSettle();
      expect(safety.blockedIds, isEmpty);
    });

    testWidgets('the sheet scrolls at 200 percent with its buttons pinned and full width', (t) async {
      await open(t, FakeSafetyApi(), scale: 2.0, size: const Size(360, 800));
      expect(t.takeException(), isNull);
      expect(t.getSize(sheetBtn('Send report')).width, greaterThan(250));
      expect(t.getSize(sheetBtn('Send report')).height, greaterThanOrEqualTo(48));
    });
  });

  group('the Block sheet (UX 3.2, D33 #3 and #9)', () {
    Future<void> openBlock(WidgetTester t, FakeSafetyApi safety, {double scale = 1.0, Size size = const Size(360, 1800)}) async {
      await openJob(t, safety: safety, scale: scale, size: size);
      await openMenu(t);
      await t.tap(find.text('Block this employer'));
      await t.pumpAndSettle();
    }

    testWidgets('says what happens, that nobody is told, and uses a serious button', (t) async {
      await openBlock(t, FakeSafetyApi());
      expect(find.text('Block Raju Motors?'), findsOneWidget);
      expect(find.text('You will not see each other\'s jobs, applications or profile.'), findsOneWidget);
      expect(find.text('Any application between you is cancelled. Phone numbers stop working between you, once any money owed is settled.'), findsOneWidget);
      expect(find.text('They will not be told that you blocked them.'), findsOneWidget);
      expect(t.widget<FmwButton>(sheetBtn('Block')).serious, isTrue);
    });

    testWidgets('Block calls the server, leaves the job and says the name is blocked with where to undo it', (t) async {
      final safety = FakeSafetyApi();
      await openBlock(t, safety);
      await t.tap(sheetBtn('Block'));
      await t.pumpAndSettle();
      expect(safety.blockedIds, ['emp-1']);
      expect(find.text('Raju Motors is blocked. You can undo this in Settings.'), findsOneWidget);
    });

    for (final (name, error, line) in [
      ('limit', const ApiError(ApiErrorCode.blockLimit), 'You have blocked as many people as we allow. Unblock someone first.'),
      ('offline', const ApiError(ApiErrorCode.network), 'No internet. Your details are still here. Connect and try again.'),
      ('not found', const ApiError(ApiErrorCode.notFound), 'We could not block right now. Try again.'),
    ]) {
      testWidgets('$name: fixed copy and the sheet stays', (t) async {
        final safety = FakeSafetyApi()..blockError = error;
        await openBlock(t, safety);
        await t.tap(sheetBtn('Block'));
        await t.pumpAndSettle();
        expect(find.text(line), findsOneWidget);
        expect(find.text('Block Raju Motors?'), findsOneWidget);
      });
    }

    /// A worker with a Confirmed booking opens the block sheet on the job screen (K05).
    Future<FakeWorkApi> openBooked(WidgetTester t, {required CancelPreview preview, double startHours = 30, ApiError? previewError}) async {
      final job = testFeedJob(id: 'job-1', title: 'Wedding waiter', startHours: startHours);
      final d = JobDetail(
        job: job,
        description: '',
        requirements: '',
        neededCount: 2,
        backupCount: 1,
        jobStatus: 'open',
        applicationsOpen: false,
        employerId: 'emp-1',
        mine: const OwnApplication(id: 'a1', status: AppStatus.accepted),
      );
      final feed = FakeFeedApi(jobs: testFeedJobs(3))..details[job.id] = d;
      final work = FakeWorkApi(apps: [testApp(id: 'a1', jobId: 'job-1', bucket: MyBucket.confirmed)])
        ..preview = preview
        ..previewError = previewError;
      final c = await pumpWork(t, feed: feed, work: work, backend: backend(), size: const Size(360, 1800));
      c.read(routerProvider).push(Routes.jobDetailPath('job-1'), extra: job);
      await t.pumpAndSettle();
      await openMenu(t);
      await t.tap(find.text('Block this employer'));
      await t.pumpAndSettle();
      return work;
    }

    for (final (kind, words) in [
      ('early', 'More than 24 hours away. This is an early cancel. Your reliability drops a little.'),
      ('late', 'Less than 24 hours away. This is a late cancel. Your reliability drops more. The employer may not find someone in time.'),
      ('free', 'You were confirmed a short while ago. You can cancel now without affecting your reliability.'),
    ]) {
      testWidgets('D34 #2: a booking not yet started shows the $kind cancel effect before Block works', (t) async {
        final work = await openBooked(t, preview: CancelPreview(kind: kind));
        expect(work.calls, contains('cancelPreview'));
        expect(find.text('This also cancels your booking. It counts the same as cancelling it yourself.'), findsOneWidget);
        expect(find.text(words), findsOneWidget);
        expect(find.textContaining('without it counting against you'), findsNothing, reason: 'the old promise is gone');
        expect(t.widget<FmwButton>(sheetBtn('Block')).onPressed, isNotNull);
      });
    }

    testWidgets('D34 #2: Block stays off until the effect is known; a failed check offers Retry', (t) async {
      await openBooked(t, preview: const CancelPreview(kind: 'early'), previewError: const ApiError(ApiErrorCode.network));
      expect(find.text('We could not check what this does to your booking. Try again.'), findsOneWidget);
      expect(t.widget<FmwButton>(sheetBtn('Block')).onPressed, isNull);
      expect(sheetBtn('Retry'), findsOneWidget);
    });

    testWidgets('D34 #1: a job that has started keeps the booking as it is, and says so', (t) async {
      final work = await openBooked(t, preview: const CancelPreview(kind: 'late'), startHours: -2);
      expect(find.text('This job has already started. The booking stays as it is.'), findsOneWidget);
      expect(work.calls, isNot(contains('cancelPreview')));
      expect(find.text('This also cancels your booking. It counts the same as cancelling it yourself.'), findsNothing);
      expect(t.widget<FmwButton>(sheetBtn('Block')).onPressed, isNotNull);
    });

    testWidgets('at 200 percent the sheet scrolls and the Block button stays full width', (t) async {
      await openBlock(t, FakeSafetyApi(), scale: 2.0, size: const Size(360, 800));
      expect(t.takeException(), isNull);
      expect(t.getSize(sheetBtn('Block')).width, greaterThan(250));
    });
  });

  group('the employer blocks a Confirmed worker: the cost comes first (D33 #9)', () {
    FakeWorkApi hiringWork({RemovePreview? preview, ApiError? previewError}) => FakeWorkApi()
      ..removePreviewValue = preview ?? const RemovePreview(tier: 2, workerName: 'Arun K.', amountInr: 200, capInr: 300)
      ..removePreviewError = previewError
      ..applicantRows = [
        testRow(id: 'a1', name: 'Arun K.', status: AppStatus.accepted, contact: ContactState.available, saidYes: true, canUnaccept: true, workerId: 'w-1'),
        testRow(id: 'a2', name: 'Anu M.', status: AppStatus.pending, workerId: 'w-2'),
      ];

    Future<void> openList(WidgetTester t, FakeWorkApi work, FakeSafetyApi safety, {double scale = 1.0, Size size = const Size(360, 2400)}) async {
      await pumpWork(
        t,
        work: work,
        mode: AppMode.employer,
        backend: backend(mode: AppMode.employer),
        safety: safety,
        textScale: scale,
        size: size,
        posts: FakeEmployerJobs(posts: [testPost(id: 'p1', title: 'Wedding waiter', start: feedAt(48))]),
        path: Routes.applicantsPath('p1'),
      );
    }

    Future<void> menuOf(WidgetTester t, int index) async {
      await t.tap(find.byType(PopupMenuButton<int>).at(index));
      await t.pumpAndSettle();
    }

    testWidgets('a pending applicant: Report and Block, and the block sheet shows no cost', (t) async {
      final safety = FakeSafetyApi();
      await openList(t, hiringWork(), safety);
      await menuOf(t, 0);
      expect(find.text('Report this person'), findsOneWidget);
      expect(find.text('Block this person'), findsOneWidget);
      await t.tap(find.text('Block this person'));
      await t.pumpAndSettle();
      expect(find.text('Block Anu M.?'), findsOneWidget);
      expect(find.textContaining('You may owe'), findsNothing);
      await t.tap(sheetBtn('Block'));
      await t.pumpAndSettle();
      expect(safety.blockedIds, ['w-2']);
    });

    testWidgets('Report this person sends the worker id as a user target', (t) async {
      final safety = FakeSafetyApi();
      await openList(t, hiringWork(), safety);
      await menuOf(t, 0);
      await t.tap(find.text('Report this person'));
      await t.pumpAndSettle();
      expect(find.text('Did not pay'), findsNothing, reason: 'only a worker reports non-payment');
      await t.tap(find.text('Something else'));
      await t.pump();
      await t.tap(sheetBtn('Send report'));
      await t.pumpAndSettle();
      expect(safety.reports.single, (type: ReportTarget.user, id: 'w-2', reason: ReportReason.other, note: ''));
      expect(find.text('Block this person too?'), findsOneWidget);
    });

    testWidgets('a Confirmed worker at tier 2: the amount is on the sheet before Block works', (t) async {
      final safety = FakeSafetyApi();
      await openList(t, hiringWork(), safety);
      await t.tap(find.byType(FmwFilterChip).at(1));
      await t.pumpAndSettle();
      await menuOf(t, 0);
      await t.tap(find.text('Block this person'));
      await t.pumpAndSettle();
      expect(find.text('Block Arun K.?'), findsOneWidget);
      expect(find.text('You have booked this worker. Blocking works like removing them, so the same cost applies.'), findsOneWidget);
      expect(find.textContaining('Rs 200'), findsOneWidget);
      expect(find.textContaining('Rs 300'), findsOneWidget);
      expect(t.widget<FmwButton>(sheetBtn('Block')).onPressed, isNotNull);
      await t.tap(sheetBtn('Block'));
      await t.pumpAndSettle();
      expect(safety.blockedIds, ['w-1']);
    });

    testWidgets('D34 #1: on a job that has started the sheet shows no cost, says the booking stays, and blocks', (t) async {
      final safety = FakeSafetyApi();
      final work = hiringWork();
      work.job = ApplicantJob(
        jobId: 'p1',
        title: 'Wedding waiter',
        startAt: feedAt(-3),
        endAt: feedAt(3),
        neededCount: 3,
        confirmedCount: 1,
        backupCount: 1,
        backupFilled: 0,
      );
      await openList(t, work, safety);
      await t.tap(find.byType(FmwFilterChip).at(1));
      await t.pumpAndSettle();
      await menuOf(t, 0);
      await t.tap(find.text('Block this person'));
      await t.pumpAndSettle();
      expect(find.text('This job has already started. The booking stays as it is.'), findsOneWidget);
      expect(find.textContaining('You may owe'), findsNothing);
      expect(work.calls, isNot(contains('removePreview')));
      expect(t.widget<FmwButton>(sheetBtn('Block')).onPressed, isNotNull);
      await t.tap(sheetBtn('Block'));
      await t.pumpAndSettle();
      expect(safety.blockedIds, ['w-1']);
    });

    testWidgets('the cost could not be read: Block stays off, with Retry', (t) async {
      final work = hiringWork(previewError: const ApiError(ApiErrorCode.network));
      final safety = FakeSafetyApi();
      await openList(t, work, safety);
      await t.tap(find.byType(FmwFilterChip).at(1));
      await t.pumpAndSettle();
      await menuOf(t, 0);
      await t.tap(find.text('Block this person'));
      await t.pumpAndSettle();
      expect(find.text('We could not check the cost. Try again.'), findsOneWidget);
      expect(t.widget<FmwButton>(sheetBtn('Block')).onPressed, isNull);
      work.removePreviewError = null;
      await t.tap(sheetBtn('Retry'));
      await t.pumpAndSettle();
      expect(t.widget<FmwButton>(sheetBtn('Block')).onPressed, isNotNull);
      expect(safety.blockedIds, isEmpty);
    });

    testWidgets('a row the server gave no worker id has no menu', (t) async {
      final work = FakeWorkApi()..applicantRows = [testRow(id: 'a2', name: 'Anu M.', status: AppStatus.pending)];
      await openList(t, work, FakeSafetyApi());
      expect(find.byType(PopupMenuButton<int>), findsNothing);
    });
  });

  group('Blocked people (UX 3.5)', () {
    Future<ProviderContainer> openList(WidgetTester t, FakeSafetyApi safety, {double scale = 1.0, Size size = const Size(360, 1800)}) async {
      final c = await pumpWork(t, safety: safety, backend: backend(), textScale: scale, size: size);
      c.read(routerProvider).push(Routes.blockedPeople);
      await t.pumpAndSettle();
      return c;
    }

    final people = [
      BlockedPerson(userId: 'e-1', isEmployer: true, name: 'Anand Hardware', blockedAt: DateTime.utc(2026, 11, 3, 5)),
      BlockedPerson(userId: 'w-1', isEmployer: false, name: 'Meera K.', blockedAt: DateTime.utc(2026, 11, 4, 5)),
    ];

    testWidgets('grouped by role with names and dates only', (t) async {
      await openList(t, FakeSafetyApi(blocked: people));
      expect(find.text('Blocked people'), findsOneWidget);
      expect(find.text('Employers'), findsOneWidget);
      expect(find.text('Workers'), findsOneWidget);
      expect(find.text('Anand Hardware'), findsOneWidget);
      expect(find.text('Meera K.'), findsOneWidget);
      expect(find.textContaining('Blocked 3 Nov'), findsOneWidget);
      await expectNothingPrivate(t);
    });

    testWidgets('a row reads as one thing with its Unblock button', (t) async {
      await openList(t, FakeSafetyApi(blocked: people));
      final h = t.ensureSemantics();
      expect(find.bySemanticsLabel(RegExp(r'^Anand Hardware, Employer, Blocked 3 Nov\. Unblock button\.')), findsOneWidget);
      h.dispose();
    });

    testWidgets('empty: the words, no illustration', (t) async {
      await openList(t, FakeSafetyApi());
      expect(find.text('You have not blocked anyone.'), findsOneWidget);
      expect(find.text('If someone bothers you, open their job or profile and tap the three dots.'), findsOneWidget);
    });

    testWidgets('Unblock asks first and says what stays cancelled; then the row goes', (t) async {
      final safety = FakeSafetyApi(blocked: people);
      await openList(t, safety);
      await t.tap(btn('Unblock').first);
      await t.pumpAndSettle();
      expect(find.text('Unblock Anand Hardware?'), findsOneWidget);
      expect(find.text('You will see each other\'s jobs again. Applications we cancelled stay cancelled.'), findsOneWidget);
      await t.tap(sheetBtn('Cancel'));
      await t.pumpAndSettle();
      expect(safety.unblockedIds, isEmpty);
      await t.tap(btn('Unblock').first);
      await t.pumpAndSettle();
      await t.tap(sheetBtn('Unblock'));
      await t.pumpAndSettle();
      expect(safety.unblockedIds, ['e-1']);
      expect(find.text('Anand Hardware'), findsNothing);
      expect(find.text('Meera K.'), findsOneWidget);
    });

    testWidgets('a failed load is an error with Retry, never an empty list', (t) async {
      final safety = FakeSafetyApi(blocked: people)..listError = const ApiError(ApiErrorCode.server);
      await openList(t, safety);
      expect(find.text('Could not load this list. Try again.'), findsOneWidget);
      expect(find.text('You have not blocked anyone.'), findsNothing);
      safety.listError = null;
      await t.tap(btn('Retry'));
      await t.pumpAndSettle();
      expect(find.text('Anand Hardware'), findsOneWidget);
    });

    testWidgets('at 200 percent the rows wrap and nothing overflows', (t) async {
      await openList(t, FakeSafetyApi(blocked: people), scale: 2.0, size: const Size(360, 900));
      expect(t.takeException(), isNull);
      expect(t.getSize(btn('Unblock').first).height, greaterThanOrEqualTo(48));
    });

    testWidgets('the Me tab has the row in both spaces, only while blocks are on', (t) async {
      for (final mode in [AppMode.seeker, AppMode.employer]) {
        final c = await pumpWork(t, backend: backend(mode: mode), mode: mode, size: const Size(360, 1800));
        c.read(routerProvider).go(mode == AppMode.seeker ? Routes.me : Routes.employerMe);
        await t.pumpAndSettle();
        expect(find.text('Blocked people'), findsOneWidget, reason: mode.name);
        await t.pumpWidget(const SizedBox.shrink());
        await t.pump(const Duration(milliseconds: 10));
      }
      final c = await pumpWork(t, backend: backend(on: false), size: const Size(360, 1800));
      c.read(routerProvider).go(Routes.me);
      await t.pumpAndSettle();
      expect(find.text('Blocked people'), findsNothing);
    });
  });

  group('the slice 6 Report buttons are switched on', () {
    Future<void> openBooking(WidgetTester t, {required bool on, FakeSafetyApi? safety, MyApplication? app}) async {
      final c = await pumpWork(t, work: FakeWorkApi(apps: [app ?? done()]), backend: backend(on: on), safety: safety, size: const Size(360, 2400));
      c.read(routerProvider).push(Routes.bookingPath('app-1'));
      await t.pumpAndSettle();
    }

    testWidgets('Not yet after the call window: "Report this" opens the sheet with Did not pay chosen', (t) async {
      final safety = FakeSafetyApi();
      await openBooking(t, on: true, safety: safety);
      await t.tap(btn('Not yet'));
      await t.pumpAndSettle();
      expect(find.text('The call window has closed. If you are still not paid, you can report it.'), findsOneWidget);
      expect(find.textContaining('is coming'), findsNothing);
      await t.tap(sheetBtn('Report this'));
      await t.pumpAndSettle();
      expect(t.widget<FmwButton>(sheetBtn('Send report')).onPressed, isNotNull, reason: 'Did not pay is already chosen');
      await t.tap(sheetBtn('Send report'));
      await t.pumpAndSettle();
      expect(safety.reports.single.reason, ReportReason.unpaid);
      expect(safety.reports.single.id, 'job-1');
      expect(safety.reports.single.type, ReportTarget.job);
    });

    testWidgets('with the switch off the slice 6 line stays and there is no Report button', (t) async {
      await openBooking(t, on: false);
      await t.tap(btn('Not yet'));
      await t.pumpAndSettle();
      expect(find.text('The call window has closed. A way to report this is coming.'), findsOneWidget);
      expect(btn('Report this'), findsNothing);
    });

    testWidgets('a 1 or 2 star rating offers Report; 4 stars does not', (t) async {
      await openBooking(t, on: true, safety: FakeSafetyApi());
      await t.tap(btn('Rate'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('star2')));
      await t.pumpAndSettle();
      expect(find.text('Something went wrong? You can report a problem.'), findsOneWidget);
      await t.tap(sheetBtn('Report'));
      await t.pumpAndSettle();
      expect(find.text('Report this job'), findsWidgets);
      await t.tap(sheetBtn('Cancel'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('star4')));
      await t.pumpAndSettle();
      expect(find.text('Something went wrong? You can report a problem.'), findsNothing);
    });

    testWidgets('a rating sheet with the switch off has no Report line', (t) async {
      await openBooking(t, on: false);
      await t.tap(btn('Rate'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('star1')));
      await t.pumpAndSettle();
      expect(find.text('Something went wrong? You can report a problem.'), findsNothing);
    });

    testWidgets('K09 contact section: "Report a problem" under Call and WhatsApp', (t) async {
      final c = await pumpWork(
        t,
        work: FakeWorkApi(apps: [testApp(bucket: MyBucket.confirmed, confirmedAt: feedNow, contactAllowed: true, employerId: 'emp-1')]),
        backend: backend(),
        safety: FakeSafetyApi(),
        size: const Size(360, 2400),
      );
      c.read(routerProvider).push(Routes.bookingPath('app-1'));
      await t.pumpAndSettle();
      await t.tap(btn('Report a problem'));
      await t.pumpAndSettle();
      expect(find.text('Report this job'), findsWidgets);
    });
  });

  group('copy rules (D33, UX 0)', () {
    final arb = (jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map).cast<String, dynamic>();
    bool mineKey(String k) =>
        !k.startsWith('@') &&
        (k.startsWith('report') ||
            k.startsWith('blockList') ||
            (k.startsWith('block') && !k.startsWith('blocked')) ||
            k == 'meBlocked' ||
            k == 'paidReport' ||
            k == 'paidNotYetClosedReport' ||
            k.startsWith('rateProblem'));
    final mine = [for (final k in arb.keys) if (mineKey(k)) k];

    test('there are keys to check', () => expect(mine.length, greaterThan(50)));

    test('no Verified, no exclamation mark, no phone number, no emoji in any of them', () {
      for (final k in mine) {
        final v = arb[k] as String;
        expect(v.toLowerCase().contains('verif'), isFalse, reason: k);
        expect(v.contains('!'), isFalse, reason: k);
        expect(v.contains('+91') || RegExp(r'\d{6,}').hasMatch(v), isFalse, reason: k);
        expect(RegExp(r'[\u{1F300}-\u{1FAFF}\u2600-\u27BF]', unicode: true).hasMatch(v), isFalse, reason: k);
      }
    });

    test('the blocked person never sees the word block: no alert, notification or booking line says it', () {
      for (final k in arb.keys) {
        if (k.startsWith('@')) continue;
        final shownToOthers =
            k.startsWith('notif') || k.startsWith('stub') || k.startsWith('alerts') || k.startsWith('bookingCancelled') || k.startsWith('workerJob') || k.startsWith('cancelNotice');
        if (shownToOthers) expect((arb[k] as String).toLowerCase().contains('block'), isFalse, reason: k);
      }
    });

    test('the confirmation promises nothing about the outcome or a time', () {
      final all = ['reportDoneTitle', 'reportDoneBody'].map((k) => arb[k] as String).join(' ');
      expect(RegExp(r'within|hours|days|we will (remove|ban|tell|call)', caseSensitive: false).hasMatch(all), isFalse);
    });

    test('the safety screens contain no swipe, long press, print or log', () {
      for (final f in Directory('lib/features/safety').listSync().whereType<File>()) {
        final s = f.readAsStringSync();
        expect(RegExp(r'Dismissible|onLongPress|onHorizontalDrag|onSecondaryTap').hasMatch(s), isFalse, reason: f.path);
        expect(RegExp(r'\b(print|debugPrint|log)\(').hasMatch(s), isFalse, reason: f.path);
      }
    });
  });
}
