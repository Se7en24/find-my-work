import 'dart:async';

import 'package:find_my_work/app/employer_providers.dart';
import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/app/work_providers.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_work.dart';
import 'support/fakes.dart';
import 'support/work_helpers.dart';

/// Slice 5a round 1: E15 and E16 (money) and E12 (attendance), UX 2.20.14 items 22 to 31.

const _net = ApiError(ApiErrorCode.network);

Finder btn(String label) => find.widgetWithText(FmwButton, label);

Future<void> tapBtn(WidgetTester t, String label) async {
  final f = btn(label).last;
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> tapChoice(WidgetTester t, String label) async {
  final f = find.bySemanticsLabel(label);
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> tapText(WidgetTester t, String text) async {
  final f = find.text(text).first;
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

FakeBackend hiring({bool cancelsLate = false, int owed = 0}) => FakeBackend(
  me: testMe(
    mode: AppMode.employer,
    employer: EmployerSummary(
      businessName: 'Hotel Anand',
      type: EmployerType.restaurant,
      areaId: 1,
      displayLabel: 'Hotel Anand',
      tier: 'established',
      cancelsLate: cancelsLate,
      owedTotalInr: owed,
    ),
  ),
);

MyCompensation owing(List<EmployerOwedItem> items, {bool blocked = true, bool late = false, int review = 0}) => MyCompensation(
  employer: EmployerOwed(
    owedTotalInr: items.where((i) => i.state.isOpen).fold(0, (a, i) => a + (i.amountInr ?? 0)),
    owedCount: items.where((i) => i.state.isOpen).length,
    postingBlocked: blocked,
    cancelsLate: late,
    flaggedReviewCount: review,
    items: items,
  ),
);

Future<ProviderContainer> openOwed(WidgetTester t, FakeWorkApi work, {FakeLauncher? launcher, double textScale = 1.0, bool late = false}) =>
    pumpWork(
      t,
      work: work,
      mode: AppMode.employer,
      backend: hiring(cancelsLate: late),
      launcher: launcher,
      textScale: textScale,
      posts: FakeEmployerJobs(posts: [testPost()]),
      path: Routes.owed,
    );

void main() {
  group('E15 Pay your workers (items 22 to 24, 27)', () {
    testWidgets('every state has its words: owed, employer says paid, received, closed automatically, under review', (t) async {
      final work = FakeWorkApi()
        ..compensation = owing([
          testOwed(),
          testOwed(id: 'r2', app: 'a2', name: 'Anu M.', state: CompState.employerSaysPaid),
          testOwed(id: 'r3', app: 'a3', name: 'Ravi S.', state: CompState.received),
          testOwed(id: 'r4', app: 'a4', name: 'Mini P.', state: CompState.closedAutomatically, settledAt: feedAt(-2)),
          testOwed(id: 'r5', app: 'a5', name: 'Jose T.', state: CompState.underReview),
        ]);
      await openOwed(t, work);
      expect(find.text('Owed Rs 200'), findsOneWidget);
      expect(btn('I paid'), findsOneWidget);
      expect(find.textContaining('If Arun does not answer by'), findsOneWidget);
      expect(find.text('Waiting for Anu to confirm.'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('Received'), findsNWidgets(2));
      expect(find.textContaining('Closed automatically on'), findsOneWidget);
      expect(find.text('Under review'), findsOneWidget);
      expect(find.text('We are checking this cancel. It does not stop you posting.'), findsOneWidget);
    });

    testWidgets('the total counts only owed and employer-says-paid rows, and posting is said to be paused', (t) async {
      final work = FakeWorkApi()
        ..compensation = owing([
          testOwed(),
          testOwed(id: 'r2', app: 'a2', name: 'Anu M.', state: CompState.employerSaysPaid),
          testOwed(id: 'r3', app: 'a3', name: 'Ravi S.', state: CompState.received),
          testOwed(id: 'r5', app: 'a5', name: 'Jose T.', state: CompState.underReview),
        ]);
      await openOwed(t, work);
      expect(find.text('You owe Rs 400 in total.'), findsOneWidget);
      expect(find.text('Posting is paused until every worker shows Received.'), findsOneWidget);
      expect(find.text('You pay each worker directly. They tell us when they receive it.'), findsOneWidget);
    });

    testWidgets('the auto-close sentence uses the date the server sent', (t) async {
      final work = FakeWorkApi()
        ..compensation = owing([testOwed(autoAt: DateTime.utc(2026, 11, 29, 10, 30))]);
      await openOwed(t, work);
      // 29 Nov 2026 is a Sunday; 10:30 UTC is 4 PM in Kottayam.
      expect(find.textContaining('If Arun does not answer by Sun 29 Nov'), findsOneWidget);
    });

    testWidgets('"Cancels late" shows as the record line only when the band applies', (t) async {
      final work = FakeWorkApi()..compensation = owing([testOwed()], late: true);
      await openOwed(t, work, late: true);
      expect(find.text('Workers see "Cancels late" on your jobs.'), findsOneWidget);
    });

    testWidgets('no record line without the band', (t) async {
      final other = FakeWorkApi()..compensation = owing([testOwed()]);
      await openOwed(t, other);
      expect(find.textContaining('Cancels late'), findsNothing);
    });

    testWidgets('I paid: Yes sends the record id once and the row moves to "Waiting for Arun to confirm."', (t) async {
      final work = FakeWorkApi()..compensation = owing([testOwed()]);
      await openOwed(t, work);
      await tapBtn(t, 'I paid');
      expect(find.text('Did you pay Arun K. Rs 200?'), findsOneWidget);
      expect(find.text('We will ask Arun to confirm. We do not check payments.'), findsOneWidget);
      await tapBtn(t, 'Yes, I paid');
      expect(work.paidRecords, ['r1']);
      expect(find.text('Waiting for Arun to confirm.'), findsOneWidget);
      expect(btn('I paid'), findsNothing);
    });

    testWidgets('I paid: "Not yet" changes nothing', (t) async {
      final work = FakeWorkApi()..compensation = owing([testOwed()]);
      await openOwed(t, work);
      await tapBtn(t, 'I paid');
      await tapBtn(t, 'Not yet');
      expect(work.paidRecords, isEmpty);
      expect(btn('I paid'), findsOneWidget);
    });

    testWidgets('I paid offline refuses inline and keeps the sheet; a changed record says so', (t) async {
      final work = FakeWorkApi()..compensation = owing([testOwed()]);
      await openOwed(t, work);
      await tapBtn(t, 'I paid');
      work.paidError = _net;
      await tapBtn(t, 'Yes, I paid');
      expect(find.text('No internet. Not sent. Connect and try again.'), findsOneWidget);
      expect(find.text('Did you pay Arun K. Rs 200?'), findsOneWidget);
      work.paidError = const ApiError(ApiErrorCode.invalidState);
      await tapBtn(t, 'Yes, I paid');
      expect(find.text('This amount has already changed.'), findsOneWidget);
    });

    testWidgets('Call and WhatsApp only when the server says contact is open; the number is never on the screen', (t) async {
      final launcher = FakeLauncher();
      final work = FakeWorkApi()..compensation = owing([testOwed()]);
      await openOwed(t, work, launcher: launcher);
      expect(btn('Call Arun'), findsOneWidget);
      expect(find.textContaining('You can call until'), findsOneWidget);
      expect(work.count('contact'), 0);
      await expectNothingPrivate(t);
      await tapBtn(t, 'Call Arun');
      expect(work.count('contact'), 1);
      expect(launcher.opened, ['dial:$fakeNumber']);
      await expectNothingPrivate(t);
    });

    testWidgets('contact states: waiting for the worker, closed, and none for settled rows', (t) async {
      final work = FakeWorkApi()
        ..compensation = owing([
          testOwed(contact: ContactState.waitingWorker),
          testOwed(id: 'r2', app: 'a2', name: 'Anu M.', contact: ContactState.expired),
          testOwed(id: 'r3', app: 'a3', name: 'Ravi S.', state: CompState.received),
        ]);
      await openOwed(t, work);
      expect(find.text('Arun has not shared their number. They can call you.'), findsOneWidget);
      expect(find.text('Contact closed.'), findsOneWidget);
      expect(btn('Call Arun'), findsNothing);
      expect(btn('Call Anu'), findsNothing);
      expect(btn('Call Ravi'), findsNothing);
    });

    testWidgets('empty state: "You owe nothing right now."', (t) async {
      final empty = FakeWorkApi()..compensation = owing(const [], blocked: false);
      await openOwed(t, empty);
      expect(find.text('You owe nothing right now.'), findsOneWidget);
      expect(find.text('Amounts you owe after a late cancel show here.'), findsOneWidget);
    });

    testWidgets('loading shows the screen and skeletons first', (t) async {
      final slow = FakeWorkApi()..holdCompensation = Completer<void>();
      await pumpWork(t, work: slow, mode: AppMode.employer, backend: hiring(), path: Routes.owed, settle: false);
      expect(find.text('Pay your workers'), findsOneWidget);
      expect(find.text('You owe nothing right now.'), findsNothing);
      slow.holdCompensation!.complete();
      await t.pumpAndSettle();
      expect(find.text('You owe nothing right now.'), findsOneWidget);
    });

    testWidgets('a failed load says so and Retry loads the list', (t) async {
      final bad = FakeWorkApi()..compensationError = const ApiError(ApiErrorCode.server);
      await openOwed(t, bad);
      expect(find.text('We could not load what you owe.'), findsOneWidget);
      bad
        ..compensationError = null
        ..compensation = owing([testOwed()]);
      await tapBtn(t, 'Retry');
      expect(find.text('You owe Rs 200 in total.'), findsOneWidget);
    });

    testWidgets('offline: "No internet. Connect to see what you owe." with Retry and no list kept', (t) async {
      final off = FakeWorkApi()..compensationError = _net;
      await openOwed(t, off);
      expect(find.text('No internet. Connect to see what you owe.'), findsOneWidget);
      expect(btn('Retry'), findsOneWidget);
    });

    testWidgets('nothing of the list is kept on the phone: no cache provider holds it', (t) async {
      final cache = MemoryMyJobsCache();
      final work = FakeWorkApi()..compensation = owing([testOwed()]);
      await pumpWork(t, work: work, mode: AppMode.employer, backend: hiring(), cache: cache, path: Routes.owed);
      expect(cache.saved, isNull);
    });

    testWidgets('200 percent text: rows stack and nothing overflows', (t) async {
      final work = FakeWorkApi()
        ..compensation = owing([
          testOwed(name: 'Arun Kumar Pillai'),
          testOwed(id: 'r2', app: 'a2', name: 'Anu M.', state: CompState.employerSaysPaid),
        ]);
      await openOwed(t, work, textScale: 2.0, );
      expect(t.takeException(), isNull);
    });
  });

  group('E16 Posting blocked (item 25)', () {
    Future<ProviderContainer> postTab(WidgetTester t, FakeWorkApi work) =>
        pumpWork(t, work: work, mode: AppMode.employer, backend: hiring(owed: 600), path: Routes.post);

    testWidgets('the Post tab checks first: the form does not open, the total and the people are named', (t) async {
      final work = FakeWorkApi()
        ..compensation = owing([
          testOwed(),
          testOwed(id: 'r2', app: 'a2', name: 'Anu M.'),
          testOwed(id: 'r3', app: 'a3', name: 'Ravi S.'),
        ]);
      await postTab(t, work);
      expect(find.text('You cannot post right now'), findsOneWidget);
      expect(find.text('You owe Rs 600 in total to 3 workers for jobs you cancelled late. You can post again when each one says they received it.'), findsOneWidget);
      expect(find.text('Arun K. Rs 200'), findsOneWidget);
      expect(find.text('Your existing posts stay as they are. Your draft is saved.'), findsOneWidget);
      expect(find.text('Preview and post'), findsNothing);
    });

    testWidgets('more than three rows: three and "{count} more"', (t) async {
      final work = FakeWorkApi()
        ..compensation = owing([
          for (var i = 0; i < 5; i++) testOwed(id: 'r$i', app: 'a$i', name: 'Worker $i'),
        ]);
      await postTab(t, work);
      expect(find.text('2 more'), findsOneWidget);
    });

    testWidgets('See who is owed opens E15', (t) async {
      final work = FakeWorkApi()..compensation = owing([testOwed()]);
      await postTab(t, work);
      await tapBtn(t, 'See who is owed');
      expect(find.text('Pay your workers'), findsOneWidget);
    });

    testWidgets('an emergency cancel under review does not block: the form opens', (t) async {
      final work = FakeWorkApi()
        ..compensation = owing([testOwed(state: CompState.underReview)], blocked: false, review: 1);
      await postTab(t, work);
      expect(find.text('You cannot post right now'), findsNothing);
      expect(find.text('Preview and post'), findsOneWidget);
    });

    testWidgets('if the check cannot be made the form opens (the server judges on submit)', (t) async {
      final work = FakeWorkApi()..compensationError = _net;
      await postTab(t, work);
      expect(find.text('Preview and post'), findsOneWidget);
    });

    testWidgets('the draft is kept while blocked and the block lifts after the last row settles', (t) async {
      final work = FakeWorkApi()..compensation = owing(const [], blocked: false);
      final c = await postTab(t, work);
      c.read(postDraftProvider.notifier).edit((d) => d.title = 'Wedding waiter');
      work.compensation = owing([testOwed()]);
      await c.read(compensationProvider.notifier).refresh(own: true);
      await t.pumpAndSettle();
      expect(find.text('You cannot post right now'), findsOneWidget);
      expect(c.read(postDraftProvider).title, 'Wedding waiter');
      work.compensation = owing([testOwed(state: CompState.received)], blocked: false);
      await c.read(compensationProvider.notifier).refresh(own: true);
      await t.pumpAndSettle();
      expect(find.text('You cannot post right now'), findsNothing);
      expect(find.text('Preview and post'), findsOneWidget);
      expect(c.read(postDraftProvider).title, 'Wedding waiter');
    });

    testWidgets('no deadline and no threat words on the screen', (t) async {
      final work = FakeWorkApi()..compensation = owing([testOwed()]);
      await postTab(t, work);
      final words = await screenWords(t);
      for (final bad in ['deadline', 'ban', 'penalty', 'legal', 'police']) {
        expect(words.toLowerCase().contains(bad), isFalse, reason: bad);
      }
    });
  });

  group('Me tab: the Owed row', () {
    testWidgets('shows the amount and the record line, and opens E15', (t) async {
      final work = FakeWorkApi()..compensation = owing([testOwed()], late: true);
      await pumpWork(t, work: work, mode: AppMode.employer, backend: hiring(cancelsLate: true), path: Routes.employerMe);
      expect(find.text('Owed'), findsOneWidget);
      expect(find.text('You owe Rs 200'), findsOneWidget);
      expect(find.text('Workers see "Cancels late" on your jobs.'), findsOneWidget);
      await tapText(t, 'Owed');
      expect(find.text('Pay your workers'), findsOneWidget);
    });
  });

  group('E12 Who came? (items 28 to 31)', () {
    ApplicantJob job({bool canComplete = true, DateTime? completedAt, bool auto = false, double startH = -8, double endH = -2, int confirmed = 3}) =>
        ApplicantJob(
          jobId: 'p1',
          title: 'Wedding waiter',
          startAt: feedAt(startH),
          endAt: feedAt(endH),
          neededCount: 3,
          confirmedCount: confirmed,
          backupCount: 1,
          backupFilled: 1,
          canComplete: canComplete,
          completedAt: completedAt,
          autoClosed: auto,
          autoCompleteAt: feedAt(70),
        );

    List<ApplicantRow> three() => [
      testRow(id: 'a1', name: 'Arun K.', status: AppStatus.accepted),
      testRow(id: 'a2', name: 'Anu M.', status: AppStatus.accepted),
      testRow(id: 'a3', name: 'Ravi S.', status: AppStatus.accepted),
      testRow(id: 'b1', name: 'Backup B.', status: AppStatus.backup, backupPosition: 1),
    ];

    Future<ProviderContainer> openMark(WidgetTester t, FakeWorkApi work, {double textScale = 1.0}) => pumpWork(
      t,
      work: work,
      mode: AppMode.employer,
      backend: hiring(),
      textScale: textScale,
      posts: FakeEmployerJobs(posts: [testPost(start: feedAt(-8), confirmed: 3, needed: 3)]),
      path: Routes.attendancePath('p1'),
    );

    testWidgets('before the end: not reachable, only the "not ended" line', (t) async {
      final work = FakeWorkApi()
        ..job = job(canComplete: false, startH: -1, endH: 5)
        ..applicantRows = three();
      await openMark(t, work);
      expect(find.textContaining('This job has not ended yet. You can mark who came after'), findsOneWidget);
      expect(find.text('Mark job completed'), findsNothing);
      expect(find.text('All came'), findsNothing);
    });

    testWidgets('after the end: confirmed workers only, both choices start unselected, Complete is off with its reason', (t) async {
      final work = FakeWorkApi()
        ..job = job()
        ..applicantRows = three();
      await openMark(t, work);
      expect(find.text('Arun K.'), findsWidgets);
      expect(find.text('Backup B.'), findsNothing);
      expect(find.bySemanticsLabel('Arun K., Came'), findsOneWidget);
      expect(find.bySemanticsLabel('Arun K., Came, selected'), findsNothing);
      expect(t.widget<FmwButton>(btn('Mark job completed')).onPressed, isNull);
      expect(find.text('Choose for every worker to finish.'), findsWidgets);
    });

    testWidgets('"All came" selects everyone; the summary line counts; Complete sends one call and no sheet', (t) async {
      final work = FakeWorkApi()
        ..job = job()
        ..applicantRows = three();
      await openMark(t, work);
      await tapBtn(t, 'All came');
      expect(find.text('3 came, 0 no-show.'), findsOneWidget);
      await tapBtn(t, 'Mark job completed');
      expect(find.text('Mark Arun K. as no-show?'), findsNothing);
      expect(work.completedMarks, hasLength(1));
      expect(work.completedMarks.single.map((m) => (m.applicationId, m.attended)), [('a1', true), ('a2', true), ('a3', true)]);
      expect(find.textContaining('Job completed. You can change attendance until'), findsOneWidget);
    });

    testWidgets('one no-show: a confirm sheet names the worker; Go back sends nothing; Mark no-show completes', (t) async {
      final work = FakeWorkApi()
        ..job = job()
        ..applicantRows = three();
      await openMark(t, work);
      await tapChoice(t, 'Arun K., Came');
      await tapChoice(t, 'Anu M., No-show');
      await tapChoice(t, 'Ravi S., Came');
      expect(find.text('2 came, 1 no-show.'), findsOneWidget);
      await tapBtn(t, 'Mark job completed');
      expect(find.text('Mark Anu M. as no-show?'), findsOneWidget);
      expect(find.textContaining('This is recorded for Anu.'), findsOneWidget);
      await tapBtn(t, 'Go back');
      expect(work.completedMarks, isEmpty);
      await tapBtn(t, 'Mark job completed');
      await tapBtn(t, 'Mark no-show');
      expect(work.completedMarks.single.map((m) => m.attended), [true, false, true]);
    });

    testWidgets('several no-shows: the sheet says how many and lists them', (t) async {
      final work = FakeWorkApi()
        ..job = job()
        ..applicantRows = three();
      await openMark(t, work);
      await tapChoice(t, 'Arun K., No-show');
      await tapChoice(t, 'Anu M., No-show');
      await tapChoice(t, 'Ravi S., Came');
      await tapBtn(t, 'Mark job completed');
      expect(find.text('Mark 2 workers as no-show?'), findsOneWidget);
      expect(find.text('This is recorded for each of them. You can change it until 48 hours from now.'), findsOneWidget);
    });

    testWidgets('server fallbacks: incomplete, not ended, already done and offline keep the choices', (t) async {
      final work = FakeWorkApi()
        ..job = job()
        ..applicantRows = three();
      await openMark(t, work);
      await tapBtn(t, 'All came');
      work.completeError = const ApiError(ApiErrorCode.attendanceIncomplete);
      await tapBtn(t, 'Mark job completed');
      expect(find.text('Choose for every confirmed worker.'), findsOneWidget);
      work.completeError = _net;
      await tapBtn(t, 'Mark job completed');
      expect(find.text('No internet. Not saved. Connect and try again.'), findsOneWidget);
      work.completeError = const ApiError(ApiErrorCode.notEnded);
      await tapBtn(t, 'Mark job completed');
      expect(find.textContaining('This job has not ended yet.'), findsWidgets);
      work.completeError = const ApiError(ApiErrorCode.invalidState);
      await tapBtn(t, 'Mark job completed');
      expect(find.text('This job is already completed.'), findsOneWidget);
    });

    testWidgets('completed, inside the window: each mark with Change; the change sheet calls mark_attendance', (t) async {
      final work = FakeWorkApi()
        ..job = job(canComplete: false, completedAt: feedAt(-1))
        ..applicantRows = [
          testRow(id: 'a1', name: 'Arun K.', status: AppStatus.attended, attendance: AttendanceOutcome.attended, canCorrectUntil: feedAt(40)),
          testRow(id: 'a2', name: 'Anu M.', status: AppStatus.noShow, attendance: AttendanceOutcome.noShow, canCorrectUntil: feedAt(40)),
        ];
      await openMark(t, work);
      expect(find.text('Came'), findsOneWidget);
      expect(find.text('No-show'), findsOneWidget);
      expect(btn('Change'), findsNWidgets(2));
      await t.tap(btn('Change').first);
      await t.pumpAndSettle();
      expect(find.text('Change Arun K. to No-show?'), findsOneWidget);
      await tapBtn(t, 'Change to No-show');
      expect(work.markedOne, [('a1', false)]);
    });

    testWidgets('after the window: read only, "Attendance is closed."; a late change answers CORRECTION_WINDOW_CLOSED', (t) async {
      final work = FakeWorkApi()
        ..job = job(canComplete: false, completedAt: feedAt(-60))
        ..applicantRows = [testRow(id: 'a1', name: 'Arun K.', status: AppStatus.attended, attendance: AttendanceOutcome.attended)];
      await openMark(t, work);
      expect(find.text('Attendance is closed.'), findsOneWidget);
      expect(btn('Change'), findsNothing);
    });

    testWidgets('a late change answers CORRECTION_WINDOW_CLOSED and says the time has passed', (t) async {
      final open = FakeWorkApi()
        ..job = job(canComplete: false, completedAt: feedAt(-1))
        ..applicantRows = [testRow(id: 'a1', name: 'Arun K.', status: AppStatus.attended, attendance: AttendanceOutcome.attended, canCorrectUntil: feedAt(1))]
        ..markError = const ApiError(ApiErrorCode.correctionWindowClosed);
      await openMark(t, open);
      await t.tap(btn('Change').first);
      await t.pumpAndSettle();
      await tapBtn(t, 'Change to No-show');
      expect(find.text('The time to change attendance has passed.'), findsOneWidget);
    });

    testWidgets('closed by itself: no marking is offered', (t) async {
      final work = FakeWorkApi()
        ..job = job(canComplete: false, completedAt: feedAt(-1), auto: true)
        ..applicantRows = three();
      await openMark(t, work);
      expect(find.text('Closed automatically. Attendance was not marked.'), findsOneWidget);
      expect(find.text('All came'), findsNothing);
    });

    testWidgets('a failed load says so', (t) async {
      final bad = FakeWorkApi()..applicantsError = const ApiError(ApiErrorCode.server);
      await openMark(t, bad);
      expect(find.text('We could not load the workers. Try again.'), findsOneWidget);
    });

    testWidgets('offline says so', (t) async {
      final off = FakeWorkApi()..applicantsError = _net;
      await openMark(t, off);
      expect(find.text('No internet. Connect to mark who came.'), findsOneWidget);
    });

    testWidgets('200 percent text: the choices stack, nothing overflows, the pinned button stays', (t) async {
      final work = FakeWorkApi()
        ..job = job()
        ..applicantRows = three();
      await openMark(t, work, textScale: 2.0);
      expect(t.takeException(), isNull);
      expect(btn('Mark job completed'), findsOneWidget);
    });
  });
}
