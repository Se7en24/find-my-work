import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/employer/job_models.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:find_my_work/widgets/fmw_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_work.dart';
import 'support/fakes.dart';
import 'support/work_helpers.dart';

/// Slice 5a round 1, employer side (UX 2.20.14: E02, E07, E11, E14, E15, E16, E12).
/// The tier, the amounts and every "can" flag come from the fakes, exactly as the
/// server sends them: the app never computes them.

Finder btn(String label) => find.widgetWithText(FmwButton, label);

/// A button inside the open sheet (the post's own button stays behind it).
Finder sheetBtn(String label) =>
    find.descendant(of: find.byType(FmwSheetBody), matching: find.widgetWithText(FmwButton, label));

const _net = ApiError(ApiErrorCode.network);

FakeBackend hiring({bool cancelsLate = false}) => FakeBackend(
  me: testMe(
    mode: AppMode.employer,
    employer: EmployerSummary(
      businessName: 'Hotel Anand',
      type: EmployerType.restaurant,
      areaId: 1,
      displayLabel: 'Hotel Anand',
      tier: 'established',
      cancelsLate: cancelsLate,
    ),
  ),
);

Future<ProviderContainer> openPost(
  WidgetTester t,
  FakeWorkApi work,
  MyPost post, {
  double textScale = 1.0,
  Size size = const Size(360, 1800),
  String? path,
}) => pumpWork(
  t,
  work: work,
  mode: AppMode.employer,
  backend: hiring(),
  textScale: textScale,
  size: size,
  posts: FakeEmployerJobs(posts: [post]),
  path: path ?? Routes.postDetailPath(post.id),
);

JobCancelPreview preview({
  int tier = 2,
  int per = 200,
  int confirmed = 3,
  int backups = 1,
  int pending = 0,
  bool emergency = true,
  bool hourly = false,
  int cap = 300,
  List<String>? names,
}) {
  final who = names ?? ['Arun K.', 'Anu M.', 'Ravi S.', 'Mini P.', 'Jose T.'].take(confirmed).toList();
  return JobCancelPreview(
    tier: tier,
    confirmedCount: confirmed,
    backupCount: backups,
    pendingCount: pending,
    perWorkerInr: tier >= 2 ? per : 0,
    totalInr: tier >= 2 ? per * confirmed : 0,
    capInr: cap,
    isHourly: hourly,
    emergencyAvailable: emergency,
    willBlockPosting: tier >= 2,
    loggedOnRecord: tier >= 1,
    workers: tier >= 2 ? [for (final n in who) OwedLine(name: n, amountInr: per)] : const [],
  );
}

Future<void> openCancel(WidgetTester t) async {
  final b = find.bySemanticsLabel('Cancel job, opens the cost');
  await t.ensureVisible(b.first);
  await t.pump();
  await t.tap(b.first);
  await t.pumpAndSettle();
}

Future<void> tapText(WidgetTester t, String text) async {
  final f = find.text(text).first;
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  group('E11 Cancel job: the cost comes from the server (items 16 to 20)', () {
    testWidgets('tier 0 with workers confirmed: free text, plain button, no amounts', (t) async {
      final work = FakeWorkApi()..jobCancelPreviewValue = preview(tier: 0);
      await openPost(t, work, testPost(start: feedAt(48), confirmed: 3));
      await openCancel(t);
      expect(find.text('Free to cancel. Workers will be told. No cost to you.'), findsOneWidget);
      expect(find.text('3 confirmed workers will be told.'), findsOneWidget);
      expect(find.text('1 backup is told. It does not affect them.'), findsOneWidget);
      expect(find.textContaining('Rs 2'), findsNothing);
      expect(sheetBtn('Cancel job'), findsOneWidget);
      expect(find.textContaining('owe'), findsNothing);
    });

    testWidgets('tier 1: logged on the profile, no money, record line', (t) async {
      final work = FakeWorkApi()..jobCancelPreviewValue = preview(tier: 1);
      await openPost(t, work, testPost(start: feedAt(12), confirmed: 3));
      await openCancel(t);
      expect(
        find.text('This is under 24 hours before the start. It is logged on your profile. You do not pay the workers.'),
        findsOneWidget,
      );
      expect(find.text('Repeated late cancels show as "Cancels late" on your profile.'), findsOneWidget);
      expect(sheetBtn('Cancel job'), findsOneWidget);
    });

    testWidgets('tier 2: the exact amount per worker, one row each, the total, and the button names the total', (t) async {
      final work = FakeWorkApi()..jobCancelPreviewValue = preview(tier: 2, per: 200);
      await openPost(t, work, testPost(start: feedAt(5), confirmed: 3));
      await openCancel(t);
      expect(find.textContaining('This is under 8 hours before the start. You will owe each confirmed worker Rs 200, a quarter of the pay, up to Rs 300.'), findsOneWidget);
      expect(find.text('Arun K. Rs 200'), findsOneWidget);
      expect(find.text('Anu M. Rs 200'), findsOneWidget);
      expect(find.text('Ravi S. Rs 200'), findsOneWidget);
      expect(find.text('Total Rs 600 for 3 workers'), findsOneWidget);
      expect(sheetBtn('Cancel job and owe Rs 600'), findsOneWidget);
    });

    testWidgets('tier 3 says half of the pay with the same cap', (t) async {
      final work = FakeWorkApi()..jobCancelPreviewValue = preview(tier: 3, per: 300);
      await openPost(t, work, testPost(start: feedAt(1), confirmed: 3));
      await openCancel(t);
      expect(find.textContaining('This is under 2 hours before the start. You will owe each confirmed worker Rs 300, half of the pay, up to Rs 300.'), findsOneWidget);
      expect(sheetBtn('Cancel job and owe Rs 900'), findsOneWidget);
    });

    testWidgets('the cap case (Rs 2000 pay) and the hourly line come as the server sends them', (t) async {
      final work = FakeWorkApi()..jobCancelPreviewValue = preview(tier: 2, per: 300, confirmed: 2, hourly: true);
      await openPost(t, work, testPost(start: feedAt(5), confirmed: 2));
      await openCancel(t);
      expect(find.text('For hourly jobs the pay counts up to 8 hours.'), findsOneWidget);
      expect(find.text('Total Rs 600 for 2 workers'), findsOneWidget);
    });

    testWidgets('one worker: singular total; more than three rows collapse behind "Show all"', (t) async {
      final one = FakeWorkApi()..jobCancelPreviewValue = preview(tier: 2, confirmed: 1);
      await openPost(t, one, testPost(start: feedAt(5), confirmed: 1));
      await openCancel(t);
      expect(find.text('1 confirmed worker will be told.'), findsOneWidget);
      expect(find.text('Total Rs 200 for 1 worker'), findsOneWidget);
    });

    testWidgets('five workers: three rows, the total always visible, Show all opens the rest', (t) async {
      final work = FakeWorkApi()..jobCancelPreviewValue = preview(tier: 2, confirmed: 5);
      await openPost(t, work, testPost(start: feedAt(5), confirmed: 5, needed: 5));
      await openCancel(t);
      expect(find.text('Arun K. Rs 200'), findsOneWidget);
      expect(find.text('Mini P. Rs 200'), findsNothing);
      expect(find.text('Total Rs 1000 for 5 workers'), findsOneWidget);
      await tapText(t, 'Show all 5 workers');
      expect(find.text('Mini P. Rs 200'), findsOneWidget);
      expect(find.text('Jose T. Rs 200'), findsOneWidget);
    });

    testWidgets('nobody confirmed: the light sheet and the waiting line, no tier text', (t) async {
      final work = FakeWorkApi()..jobCancelPreviewValue = preview(tier: 0, confirmed: 0, backups: 0, pending: 2);
      await openPost(t, work, testPost(start: feedAt(48)));
      await openCancel(t);
      expect(find.text('Workers will not see it any more. It costs you nothing because no one is confirmed.'), findsOneWidget);
      expect(find.text('2 people have applied. They will see that the job was cancelled.'), findsOneWidget);
      expect(find.textContaining('Free to cancel'), findsNothing);
    });

    testWidgets('emergency at tier 2 replaces the money lines and the button reads "Cancel job"', (t) async {
      final work = FakeWorkApi()..jobCancelPreviewValue = preview(tier: 2, per: 200);
      await openPost(t, work, testPost(start: feedAt(5), confirmed: 3));
      await openCancel(t);
      await tapText(t, 'Medical or family emergency');
      expect(find.text('We will review this. You may not have to pay. Until we decide, you can still post jobs.'), findsOneWidget);
      expect(find.text('If we decide you owe it: Rs 200 each, Rs 600 in total.'), findsOneWidget);
      expect(sheetBtn('Cancel job'), findsOneWidget);
      expect(find.textContaining('Cancel job and owe'), findsNothing);
      expect(find.textContaining('You will owe each confirmed worker'), findsNothing);
    });

    testWidgets('emergency reviews used up: the normal amount applies and says so', (t) async {
      final work = FakeWorkApi()..jobCancelPreviewValue = preview(tier: 2, per: 200, emergency: false);
      await openPost(t, work, testPost(start: feedAt(5), confirmed: 3));
      await openCancel(t);
      await tapText(t, 'Medical or family emergency');
      expect(find.text('Emergency reviews are used up for now. The normal amount applies.'), findsOneWidget);
      expect(sheetBtn('Cancel job and owe Rs 600'), findsOneWidget);
    });

    testWidgets('emergency at tier 1 changes nothing on the sheet', (t) async {
      final work = FakeWorkApi()..jobCancelPreviewValue = preview(tier: 1);
      await openPost(t, work, testPost(start: feedAt(12), confirmed: 3));
      await openCancel(t);
      await tapText(t, 'Medical or family emergency');
      expect(find.textContaining('We will review this'), findsNothing);
      expect(sheetBtn('Cancel job'), findsOneWidget);
    });

    testWidgets('a preview that cannot load keeps the button off and Retry loads it', (t) async {
      final work = FakeWorkApi()
        ..jobCancelPreviewError = _net
        ..jobCancelPreviewValue = preview(tier: 2);
      await openPost(t, work, testPost(start: feedAt(5), confirmed: 3));
      await openCancel(t);
      expect(find.text('We could not load the cost of cancelling. Try again.'), findsOneWidget);
      expect(t.widget<FmwButton>(sheetBtn('Cancel job')).onPressed, isNull);
      work.jobCancelPreviewError = null;
      await tapBtn(t, 'Retry');
      expect(find.text('Total Rs 600 for 3 workers'), findsOneWidget);
    });

    testWidgets('the cancel button is off until a reason is chosen, and nothing is sent without one', (t) async {
      final work = FakeWorkApi()..jobCancelPreviewValue = preview(tier: 2);
      await openPost(t, work, testPost(start: feedAt(5), confirmed: 3));
      await openCancel(t);
      expect(t.widget<FmwButton>(sheetBtn('Cancel job and owe Rs 600')).onPressed, isNull);
      expect(find.text('Choose a reason to continue.'), findsWidgets);
      expect(work.count('cancelJob'), 0);
    });

    testWidgets('tier 2 confirm: the reason code is sent once and E15 opens with the top line', (t) async {
      final work = FakeWorkApi()
        ..jobCancelPreviewValue = preview(tier: 2)
        ..cancelJobResult = const CancelJobResult(tier: 2, perWorkerInr: 200)
        ..compensation = MyCompensation(
          employer: EmployerOwed(
            owedTotalInr: 600,
            owedCount: 3,
            postingBlocked: true,
            items: [testOwed(), testOwed(id: 'r2', app: 'a2', name: 'Anu M.'), testOwed(id: 'r3', app: 'a3', name: 'Ravi S.')],
          ),
        );
      await openPost(t, work, testPost(start: feedAt(5), confirmed: 3));
      await openCancel(t);
      await tapText(t, 'Bad weather');
      await tapBtn(t, 'Cancel job and owe Rs 600');
      expect(work.lastJobCancelReason, 'weather');
      expect(work.count('cancelJob'), 1);
      expect(find.text('Pay your workers'), findsOneWidget);
      expect(find.text('Job cancelled. You owe Rs 600.'), findsOneWidget);
    });

    testWidgets('tier 0 confirm: snackbar "Job cancelled." and the post moves on', (t) async {
      final work = FakeWorkApi()
        ..jobCancelPreviewValue = preview(tier: 0)
        ..cancelJobResult = const CancelJobResult();
      await openPost(t, work, testPost(start: feedAt(48), confirmed: 3));
      await openCancel(t);
      await tapText(t, 'I found someone else');
      await tapBtn(t, 'Cancel job');
      expect(work.lastJobCancelReason, 'found_worker_elsewhere');
      expect(find.text('Job cancelled.'), findsOneWidget);
    });

    testWidgets('tier 1 confirm says it is logged on the profile', (t) async {
      final work = FakeWorkApi()
        ..jobCancelPreviewValue = preview(tier: 1)
        ..cancelJobResult = const CancelJobResult(tier: 1);
      await openPost(t, work, testPost(start: feedAt(12), confirmed: 3));
      await openCancel(t);
      await tapText(t, 'Another reason');
      await tapBtn(t, 'Cancel job');
      expect(find.text('Job cancelled. It is logged on your profile.'), findsOneWidget);
    });

    testWidgets('an emergency under review: "We will review this." and the card says it is being checked', (t) async {
      final work = FakeWorkApi()
        ..jobCancelPreviewValue = preview(tier: 2)
        ..cancelJobResult = const CancelJobResult(tier: 2, underReview: true);
      await openPost(t, work, testPost(start: feedAt(5), confirmed: 3));
      await openCancel(t);
      await tapText(t, 'Medical or family emergency');
      await tapBtn(t, 'Cancel job');
      expect(work.lastJobCancelReason, 'emergency');
      expect(find.text('Job cancelled. We will review this.'), findsOneWidget);
    });

    testWidgets('time passed a line while the sheet was open: new words, "This changed...", nothing sent', (t) async {
      final work = FakeWorkApi()
        ..jobCancelPreviews.addAll([preview(tier: 2, per: 200), preview(tier: 3, per: 300)])
        ..jobCancelPreviewValue = preview(tier: 3, per: 300);
      await openPost(t, work, testPost(start: feedAt(2.1), confirmed: 3));
      await openCancel(t);
      await tapText(t, 'Bad weather');
      await tapBtn(t, 'Cancel job and owe Rs 600');
      expect(find.text('This changed because time passed.'), findsOneWidget);
      expect(sheetBtn('Cancel job and owe Rs 900'), findsOneWidget);
      expect(work.count('cancelJob'), 0);
      await tapBtn(t, 'Cancel job and owe Rs 900');
      expect(work.count('cancelJob'), 1);
    });

    testWidgets('errors: started, wrong state, offline and an unknown code keep the sheet and the reason', (t) async {
      final work = FakeWorkApi()..jobCancelPreviewValue = preview(tier: 0);
      await openPost(t, work, testPost(start: feedAt(48), confirmed: 3));
      await openCancel(t);
      await tapText(t, 'Bad weather');
      work.cancelJobError = const ApiError(ApiErrorCode.invalidState);
      await tapBtn(t, 'Cancel job');
      expect(find.text('This job cannot be cancelled now.'), findsOneWidget);
      work.cancelJobError = _net;
      await tapBtn(t, 'Cancel job');
      expect(find.text('No internet. Your job is not cancelled. Connect and try again.'), findsOneWidget);
      work.cancelJobError = const ApiError(ApiErrorCode.server);
      await tapBtn(t, 'Cancel job');
      expect(find.text('Something went wrong on our side. Your details are still here. Try again.'), findsOneWidget);
      // The reason is still chosen and the sheet is still open.
      expect(find.text('Cancel Waiter / server?'), findsOneWidget);
      expect(t.widget<FmwButton>(sheetBtn('Cancel job')).onPressed, isNotNull);
    });

    testWidgets('the tier is never named, and no id or number is on the sheet', (t) async {
      final work = FakeWorkApi()..jobCancelPreviewValue = preview(tier: 2);
      await openPost(t, work, testPost(start: feedAt(5), confirmed: 3));
      await openCancel(t);
      await expectNothingPrivate(t, also: ['tier 2', 'Tier 2', 'tier 3']);
    });
  });

  group('E07 buttons and lines for each moment (items 1 to 2)', () {
    testWidgets('open with a confirmed worker: Cancel is offered, there is no Edit, the old support line is gone', (t) async {
      await openPost(t, FakeWorkApi(), testPost(start: feedAt(48), confirmed: 2));
      expect(btn('Cancel job'), findsOneWidget);
      expect(find.text('Edit job'), findsNothing);
      expect(find.text('To cancel this job, contact support.'), findsNothing);
      expect(find.text('See applicants'), findsOneWidget);
    });

    testWidgets('open with nobody: Cancel and the "cancel and post again" line, no Edit', (t) async {
      await openPost(t, FakeWorkApi(), testPost(start: feedAt(48)));
      expect(btn('Cancel job'), findsOneWidget);
      expect(find.text('Need to change something? Cancel this job and post it again.'), findsOneWidget);
    });

    testWidgets('held: the banner and Cancel, no Edit and no applicants', (t) async {
      await openPost(t, FakeWorkApi(), testPost(start: feedAt(48), status: PostStatus.underReview, held: true));
      expect(find.text('Under review. Workers cannot see this job yet.'), findsOneWidget);
      expect(btn('Cancel job'), findsOneWidget);
      expect(find.text('Edit job'), findsNothing);
    });

    testWidgets('started and not ended: "This job has started.", no Cancel, no Mark', (t) async {
      await openPost(t, FakeWorkApi(), testPost(start: feedAt(-2), confirmed: 2, status: PostStatus.filled));
      expect(find.text('This job has started.'), findsOneWidget);
      expect(find.text('Cancel job'), findsNothing);
      expect(find.text('Mark who came'), findsNothing);
      expect(find.text('See applicants'), findsOneWidget);
    });

    testWidgets('ended, not marked: the banner with the server date and "Mark who came"', (t) async {
      final work = FakeWorkApi()
        ..job = ApplicantJob(
          jobId: 'p1',
          title: 'Wedding waiter',
          startAt: feedAt(-8),
          endAt: feedAt(-2),
          neededCount: 2,
          confirmedCount: 2,
          backupCount: 0,
          backupFilled: 0,
          canComplete: true,
          autoCompleteAt: feedAt(70),
        );
      await openPost(t, work, testPost(start: feedAt(-8), confirmed: 2, status: PostStatus.filled));
      expect(find.textContaining('Needs attendance. The job has ended. Mark who came by'), findsOneWidget);
      expect(find.textContaining('After that it closes by itself and nobody is marked.'), findsOneWidget);
      expect(btn('Mark who came'), findsOneWidget);
      expect(find.text('Cancel job'), findsNothing);
    });

    testWidgets('completed: Done pill, the 48 hour line from the server, See attendance', (t) async {
      final work = FakeWorkApi()
        ..applicantRows = [
          testRow(id: 'a1', status: AppStatus.attended, attendance: AttendanceOutcome.attended, canCorrectUntil: feedAt(40)),
          testRow(id: 'a2', name: 'Anu M.', status: AppStatus.noShow, attendance: AttendanceOutcome.noShow, canCorrectUntil: feedAt(40)),
        ];
      await openPost(t, work, testPost(start: feedAt(-30), status: PostStatus.ended, confirmed: 2, completedAt: feedAt(-1)));
      expect(find.textContaining('Job completed. You can change attendance until'), findsOneWidget);
      expect(find.text('Done'), findsWidgets);
      expect(btn('See attendance'), findsOneWidget);
    });

    testWidgets('completed after the window: "Attendance is closed."', (t) async {
      final work = FakeWorkApi()
        ..applicantRows = [testRow(id: 'a1', status: AppStatus.attended, attendance: AttendanceOutcome.attended)];
      await openPost(t, work, testPost(start: feedAt(-100), status: PostStatus.ended, confirmed: 1, completedAt: feedAt(-60)));
      expect(find.text('Attendance is closed.'), findsOneWidget);
    });

    testWidgets('closed by itself: "Closed automatically. Attendance was not marked." and nothing to mark', (t) async {
      await openPost(t, FakeWorkApi(), testPost(start: feedAt(-100), status: PostStatus.ended, confirmed: 2, autoClosed: true, completedAt: feedAt(-28)));
      expect(find.text('Closed automatically. Attendance was not marked.'), findsOneWidget);
      expect(find.text('Mark who came'), findsNothing);
      expect(find.text('See attendance'), findsNothing);
    });

    testWidgets('cancelled owing: the total and "See who is owed"', (t) async {
      final work = FakeWorkApi()
        ..compensation = MyCompensation(
          employer: EmployerOwed(owedTotalInr: 400, owedCount: 2, items: [testOwed(), testOwed(id: 'r2', app: 'a2', name: 'Anu M.')]),
        );
      await openPost(t, work, testPost(start: feedAt(20), status: PostStatus.cancelled, confirmed: 0));
      expect(find.text('You cancelled this job. You owe Rs 400 in total.'), findsOneWidget);
      await tapText(t, 'See who is owed');
      expect(find.text('Pay your workers'), findsOneWidget);
    });

    testWidgets('cancelled free and cancelled under review have their own sentences', (t) async {
      await openPost(t, FakeWorkApi(), testPost(start: feedAt(20), status: PostStatus.cancelled));
      expect(find.text('You cancelled this job.'), findsOneWidget);
    });

    testWidgets('cancelled under review: "We are checking it."', (t) async {
      final work = FakeWorkApi()
        ..compensation = MyCompensation(
          employer: EmployerOwed(flaggedReviewCount: 1, items: [testOwed(state: CompState.underReview)]),
        );
      await openPost(t, work, testPost(start: feedAt(20), status: PostStatus.cancelled));
      expect(find.text('You cancelled this job. We are checking it.'), findsOneWidget);
    });
  });

  group('E02 My Posts: attention strip and pills (item 3)', () {
    Future<ProviderContainer> myPosts(WidgetTester t, FakeWorkApi work, List<MyPost> posts) => pumpWork(
      t,
      work: work,
      mode: AppMode.employer,
      backend: hiring(),
      posts: FakeEmployerJobs(posts: posts),
      path: Routes.posts,
    );

    ApplicantJob ready(String id) => ApplicantJob(
      jobId: id,
      title: 'x',
      startAt: feedAt(-8),
      endAt: feedAt(-2),
      neededCount: 1,
      confirmedCount: 1,
      backupCount: 0,
      backupFilled: 0,
      canComplete: true,
      autoCompleteAt: feedAt(70),
    );

    testWidgets('nothing owed and nothing to mark: no strip', (t) async {
      await myPosts(t, FakeWorkApi(), [testPost(start: feedAt(48))]);
      expect(find.textContaining('Posting is paused'), findsNothing);
      expect(find.textContaining('needs attendance'), findsNothing);
    });

    testWidgets('owe row and attendance row; each opens its screen', (t) async {
      final work = FakeWorkApi()
        ..job = ready('p1')
        ..compensation = MyCompensation(employer: EmployerOwed(owedTotalInr: 600, owedCount: 3, postingBlocked: true, items: [testOwed(amount: 600)]));
      await myPosts(t, work, [testPost(id: 'p1', title: 'Wedding waiter', start: feedAt(-8), confirmed: 1, needed: 1, status: PostStatus.filled)]);
      expect(find.text('You owe Rs 600. Posting is paused.'), findsOneWidget);
      expect(find.text('Wedding waiter needs attendance.'), findsOneWidget);
      await tapText(t, 'Wedding waiter needs attendance.');
      expect(find.text('Who came?'), findsOneWidget);
    });

    testWidgets('three items: two rows then "1 more"', (t) async {
      final work = FakeWorkApi()
        ..job = ready('p1')
        ..compensation = MyCompensation(employer: EmployerOwed(owedTotalInr: 200, owedCount: 1, items: [testOwed()]));
      await myPosts(t, work, [
        testPost(id: 'p1', title: 'First job', start: feedAt(-8), confirmed: 1, needed: 1, status: PostStatus.filled),
        testPost(id: 'p2', title: 'Second job', start: feedAt(-9), confirmed: 1, needed: 1, status: PostStatus.filled),
      ]);
      expect(find.text('You owe Rs 200. Posting is paused.'), findsOneWidget);
      expect(find.text('1 more'), findsOneWidget);
    });

    testWidgets('pills: Needs attendance (in Past, on top), Done, Closed with its line, cancelled with the amount owed', (t) async {
      final work = FakeWorkApi()
        ..job = ready('p1')
        ..compensation = MyCompensation(
          employer: EmployerOwed(owedTotalInr: 200, owedCount: 1, items: [testOwed(job: 'p4')]),
        );
      await myPosts(t, work, [
        testPost(id: 'p1', title: 'Needs mark', start: feedAt(-8), confirmed: 1, needed: 1, status: PostStatus.filled),
        testPost(id: 'p2', title: 'Marked job', start: feedAt(-80), status: PostStatus.ended, confirmed: 1, completedAt: feedAt(-70)),
        testPost(id: 'p3', title: 'Auto job', start: feedAt(-120), status: PostStatus.ended, confirmed: 1, autoClosed: true, completedAt: feedAt(-40)),
        testPost(id: 'p4', title: 'Cancelled job', start: feedAt(-10), status: PostStatus.cancelled),
      ]);
      await tapText(t, 'Past');
      expect(find.text('Needs attendance'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Closed automatically.'), findsOneWidget);
      expect(find.text('You owe Rs 200'), findsOneWidget);
      // Needs attendance sits first.
      final first = t.getTopLeft(find.text('Needs mark').first).dy;
      expect(first, lessThan(t.getTopLeft(find.text('Marked job').first).dy));
    });
  });

  group('E14 removal at every tier (item 21)', () {
    Future<void> openRemove(WidgetTester t, FakeWorkApi work) async {
      work
        ..job = ApplicantJob(
          jobId: 'p1',
          title: 'Wedding waiter',
          startAt: feedAt(5),
          endAt: feedAt(11),
          neededCount: 3,
          confirmedCount: 2,
          backupCount: 1,
          backupFilled: 0,
        )
        ..applicantRows = [
          testRow(id: 'a1', name: 'Arun K.', status: AppStatus.accepted, canUnaccept: true, contact: ContactState.available, saidYes: true),
          testRow(id: 'a2', name: 'Anu M.', status: AppStatus.accepted, canUnaccept: true, contact: ContactState.available, saidYes: true),
        ];
      await pumpWork(
        t,
        work: work,
        mode: AppMode.employer,
        backend: hiring(),
        posts: FakeEmployerJobs(posts: [testPost(start: feedAt(5), confirmed: 2, needed: 3)]),
        path: Routes.applicantsPath('p1'),
      );
      await tapText(t, 'Confirmed 2');
      await tester(t, 'Remove from job');
    }

    testWidgets('tier 2 is live: the amount from the server, "Remove and owe Rs 200", no "Contact support"', (t) async {
      final work = FakeWorkApi()
        ..removePreviewValue = const RemovePreview(
          tier: 2,
          workerName: 'Arun K.',
          amountInr: 200,
          capInr: 300,
          reasons: ['not_responding', 'found_other_worker', 'worker_asked', 'schedule_change', 'emergency', 'other'],
        );
      await openRemove(t, work);
      expect(find.textContaining('You may owe Arun K. Rs 200, a quarter of the pay, up to Rs 300.'), findsOneWidget);
      expect(find.textContaining('Contact support'), findsNothing);
      expect(btn('Remove and owe Rs 200'), findsOneWidget);
    });

    testWidgets('tier 3: half of the pay; the emergency reason replaces the amount on the button', (t) async {
      final work = FakeWorkApi()
        ..removePreviewValue = const RemovePreview(
          tier: 3,
          workerName: 'Arun K.',
          amountInr: 300,
          capInr: 300,
          reasons: ['not_responding', 'emergency', 'other'],
        );
      await openRemove(t, work);
      expect(btn('Remove and owe Rs 300'), findsOneWidget);
      await tapText(t, 'Emergency');
      expect(find.text('We will review this. You may not have to pay.'), findsOneWidget);
      expect(btn('Remove Arun K.'), findsOneWidget);
    });

    testWidgets('after a tier 2 removal: the snackbar names the amount and offers "See who is owed"', (t) async {
      final work = FakeWorkApi()
        ..removePreviewValue = const RemovePreview(tier: 2, workerName: 'Arun K.', amountInr: 200, capInr: 300, reasons: ['not_responding', 'other'])
        ..unacceptResult = const UnacceptResult(tier: 2, compensationInr: 200)
        ..compensation = MyCompensation(employer: EmployerOwed(owedTotalInr: 200, owedCount: 1, items: [testOwed()]));
      await openRemove(t, work);
      await tapText(t, 'Not responding');
      await tapText(t, 'Remove and owe Rs 200');
      expect(find.text('Arun K. removed. You owe Rs 200.'), findsOneWidget);
      expect(find.text('See who is owed'), findsOneWidget);
      await tapText(t, 'See who is owed');
      expect(find.text('Pay your workers'), findsOneWidget);
    });

    testWidgets('an emergency removal under review says "We will review this."', (t) async {
      final work = FakeWorkApi()
        ..removePreviewValue = const RemovePreview(tier: 2, workerName: 'Arun K.', amountInr: 200, capInr: 300, reasons: ['emergency', 'other'])
        ..unacceptResult = const UnacceptResult(tier: 2, underReview: true);
      await openRemove(t, work);
      await tapText(t, 'Emergency');
      await tapText(t, 'Remove Arun K.');
      expect(find.text('Arun K. removed. We will review this.'), findsOneWidget);
      expect(find.text('See who is owed'), findsNothing);
    });

    testWidgets('only the removed worker has a tier line: the other Remove button is untouched', (t) async {
      final work = FakeWorkApi()
        ..removePreviewValue = const RemovePreview(tier: 2, workerName: 'Arun K.', amountInr: 200, capInr: 300, reasons: ['not_responding', 'other']);
      await openRemove(t, work);
      expect(work.count('removePreview'), 1);
      await tapText(t, 'Keep Arun K.');
      expect(find.text('Remove from job'), findsNWidgets(2));
    });
  });
}

/// Taps the first Remove button of E08 (the helper above reads better with a name).
Future<void> tester(WidgetTester t, String label) async {
  final f = find.widgetWithText(FmwButton, label).first;
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pumpAndSettle();
}

/// Taps the last button with this label (a sheet's button sits above the screen's).
Future<void> tapBtn(WidgetTester t, String label) async {
  final f = find.widgetWithText(FmwButton, label).last;
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pumpAndSettle();
}
