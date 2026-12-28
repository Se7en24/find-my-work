import 'dart:async';

import 'package:find_my_work/app/work_providers.dart';
import 'package:find_my_work/data/feed/feed_models.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/features/me/setup_screen.dart';
import 'package:find_my_work/features/seeker/apply_sheet.dart';
import 'package:find_my_work/features/seeker/booking_screen.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:find_my_work/widgets/fmw_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';
import 'support/work_helpers.dart';

const _net = ApiError(ApiErrorCode.network);

FmwButton button(WidgetTester t, String label) => t.widget<FmwButton>(find.widgetWithText(FmwButton, label));

OwnApplication mine(AppStatus s, {int? n}) => OwnApplication(id: 'app-1', status: s, appliedAt: feedAt(-2), standbyPosition: n);

Future<void> openSheet(WidgetTester t, {String label = 'Apply'}) async {
  await t.tap(find.widgetWithText(FmwButton, label));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAnekFont);

  group('K05 bar (2.19.2)', () {
    testWidgets('open job, no application: Apply is on', (t) async {
      await openJob(t, detailWith());
      expect(button(t, 'Apply').onPressed, isNotNull);
      expect(find.text('Applying opens soon.'), findsNothing);
    });

    testWidgets('full with backup places: the line and "Apply as backup"', (t) async {
      await openJob(t, detailWith(listing: ListingState.standbyOpen));
      expect(find.text('All places are taken. If a place opens, backups are called in order.'), findsOneWidget);
      expect(button(t, 'Apply as backup').onPressed, isNotNull);
    });

    testWidgets('pending: the pill, the line and "Withdraw application"', (t) async {
      await openJob(t, detailWith(mine: mine(AppStatus.pending), open: false));
      expect(find.text('You applied. Waiting for the employer.'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.widgetWithText(FmwButton, 'Withdraw application'), findsOneWidget);
      expect(find.widgetWithText(FmwButton, 'Apply'), findsNothing);
    });

    testWidgets('confirmed and standby open the booking', (t) async {
      final work = FakeWorkApi(apps: [testApp(bucket: MyBucket.confirmed)]);
      await openJob(t, detailWith(mine: mine(AppStatus.accepted), open: false), work: work);
      expect(find.text('You are confirmed for this job.'), findsOneWidget);
      await t.tap(find.widgetWithText(FmwButton, 'Open my booking'));
      await t.pumpAndSettle();
      expect(find.byType(BookingScreen), findsOneWidget);
    });

    testWidgets('standby shows the number', (t) async {
      await openJob(t, detailWith(mine: mine(AppStatus.backup, n: 2), open: false));
      expect(find.text('You are on standby, number 2.'), findsOneWidget);
      expect(find.widgetWithText(FmwButton, 'Open my booking'), findsOneWidget);
    });

    testWidgets('not selected: the line and no button', (t) async {
      await openJob(t, detailWith(mine: mine(AppStatus.rejected), open: false));
      expect(find.text('Not selected for this job.'), findsOneWidget);
      expect(find.widgetWithText(FmwButton, 'Apply'), findsNothing);
    });

    testWidgets('withdrew and the server says open: Apply again', (t) async {
      await openJob(t, detailWith(mine: mine(AppStatus.withdrawn)));
      expect(button(t, 'Apply').onPressed, isNotNull);
    });

    testWidgets('closed by the server: a dimmed Apply that does nothing and reads its reason', (t) async {
      final work = FakeWorkApi();
      await openJob(t, detailWith(open: false), work: work);
      expect(find.text('Applications for this job are closed.'), findsOneWidget);
      final apply = find.widgetWithText(FmwButton, 'Apply');
      expect(button(t, 'Apply').onPressed, isNull);
      final h = t.ensureSemantics();
      expect(t.getSemantics(apply).hint, 'Applications for this job are closed.');
      h.dispose();
      await t.tap(apply, warnIfMissed: false);
      await t.pumpAndSettle();
      expect(find.byType(ApplySheet), findsNothing);
      expect(work.count('apply'), 0);
    });

    testWidgets('started, ended and cancelled jobs with an application', (t) async {
      await openJob(t, detailWith(mine: mine(AppStatus.pending), open: false, startHours: -1));
      expect(find.text('This job has started.'), findsOneWidget);
      expect(find.widgetWithText(FmwButton, 'Apply'), findsNothing);
      await t.pumpWidget(const SizedBox());
      await openJob(t, detailWith(mine: mine(AppStatus.pending), open: false, startHours: -10));
      expect(find.text('This job has ended.'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await openJob(t, detailWith(mine: mine(AppStatus.jobCancelled), open: false, jobStatus: 'cancelled'));
      expect(find.text('This job was cancelled.'), findsOneWidget);
    });

    testWidgets('a hidden job (own, held, full, never existed) is the one unavailable screen', (t) async {
      await openJob(t, null);
      expect(find.text('This job is no longer available'), findsOneWidget);
      expect(find.widgetWithText(FmwButton, 'Apply'), findsNothing);
    });
  });

  group('K06 Apply sheet (2.19.3)', () {
    testWidgets('content: summary, three phrases, the number line, no text field', (t) async {
      await openJob(t, detailWith());
      await openSheet(t);
      expect(find.text('Apply for Wedding waiter'), findsOneWidget);
      expect(find.text('Tell the employer (optional)'), findsOneWidget);
      for (final p in ['I can reach on time', 'I have experience', 'I have a bike']) {
        expect(find.widgetWithText(FmwFilterChip, p), findsOneWidget);
      }
      expect(find.text('Your phone number is shared only if the employer confirms you.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('All places are taken now. You apply as a backup.'), findsNothing);
    });

    testWidgets('a backup job says so', (t) async {
      await openJob(t, detailWith(listing: ListingState.standbyOpen));
      await openSheet(t, label: 'Apply as backup');
      expect(find.text('All places are taken now. You apply as a backup.'), findsOneWidget);
    });

    testWidgets('the pay line shows on the first application only', (t) async {
      await openJob(t, detailWith(), size: const Size(360, 1200));
      await openSheet(t);
      expect(find.text('Pay is settled directly with the employer, outside the app.'), findsWidgets);
      await t.tap(find.widgetWithText(FmwButton, 'Send application'));
      await t.pumpAndSettle();
      Navigator.of(t.element(find.byType(ApplySheet))).pop();
      await t.pumpAndSettle();
      await openSheet(t);
      expect(
        find.descendant(of: find.byType(ApplySheet), matching: find.text('Pay is settled directly with the employer, outside the app.')),
        findsNothing,
      );
    });

    testWidgets('the clash line only with an overlapping loaded confirmed booking; Send stays on', (t) async {
      final work = FakeWorkApi(apps: [testApp(bucket: MyBucket.confirmed, jobId: 'other', startHours: 28)]);
      final (c, _) = await openJob(t, detailWith(), work: work);
      await openSheet(t);
      expect(find.textContaining('You already have a job at this time.'), findsNothing, reason: 'nothing loaded yet');
      Navigator.of(t.element(find.byType(ApplySheet))).pop();
      await t.pumpAndSettle();
      await c.read(myJobsProvider.notifier).refresh();
      await openSheet(t);
      expect(find.textContaining('You already have a job at this time.'), findsOneWidget);
      expect(button(t, 'Send application').onPressed, isNotNull);
    });

    testWidgets('Send sends once even when tapped twice, with codes only; the sent state follows', (t) async {
      final work = FakeWorkApi()..holdApply = Completer();
      final (_, feed) = await openJob(t, detailWith(), work: work);
      await openSheet(t);
      await t.tap(find.widgetWithText(FmwFilterChip, 'I have a bike'));
      await t.tap(find.widgetWithText(FmwFilterChip, 'I can reach on time'));
      await t.pump();
      await t.tap(find.widgetWithText(FmwButton, 'Send application'));
      await t.pump();
      await t.tap(find.widgetWithText(FmwButton, 'Send application'), warnIfMissed: false);
      await t.pump();
      expect(work.count('apply'), 1);
      expect(work.lastNotes, [ApplyNote.reachOnTime, ApplyNote.haveBike]);
      feed.details['job-1'] = detailWith(mine: mine(AppStatus.pending), open: false);
      work.holdApply!.complete();
      await t.pumpAndSettle();
      expect(find.text('Application sent'), findsOneWidget);
      expect(find.text('We will show the answer in My Jobs. Pull down there to check.'), findsOneWidget);
      expect(work.count('my:confirmed'), greaterThan(0), reason: 'My Jobs is refreshed');
      await t.tap(find.widgetWithText(FmwButton, 'See my jobs'));
      await t.pumpAndSettle();
      expect(find.text('My Jobs'), findsWidgets);
    });

    testWidgets('slow after 8 seconds', (t) async {
      final work = FakeWorkApi()..holdApply = Completer();
      await openJob(t, detailWith(), work: work);
      await openSheet(t);
      await t.tap(find.widgetWithText(FmwButton, 'Send application'));
      await t.pump(const Duration(seconds: 9));
      expect(find.text('Taking longer than usual.'), findsOneWidget);
      work.holdApply!.complete();
      await t.pumpAndSettle();
    });

    for (final (name, error, words) in [
      ('no internet', _net, 'No internet. Your application was not sent. Connect and try again.'),
      ('JOB_FULL', const ApiError(ApiErrorCode.jobFull), 'This job just filled up.'),
      ('APPLICATIONS_CLOSED', const ApiError(ApiErrorCode.applicationsClosed), 'Applications for this job are closed.'),
      ('JOB_STARTED', const ApiError(ApiErrorCode.jobStarted), 'Applications for this job are closed.'),
      ('ALREADY_WITHDRAWN', const ApiError(ApiErrorCode.alreadyWithdrawn), 'You cannot apply to this job again.'),
      ('TOO_MANY_PENDING', const ApiError(ApiErrorCode.tooManyPending), 'You have too many open applications. Withdraw one, then try again.'),
      ('RATE_LIMITED', const ApiError(ApiErrorCode.rateLimited), 'You have tried this too many times today. Try again tomorrow.'),
      ('server error', const ApiError(ApiErrorCode.server), 'Something went wrong on our side. Your application was not sent. Try again.'),
    ]) {
      testWidgets('failure $name: the banner, the ticked phrase is kept', (t) async {
        final work = FakeWorkApi()..applyError = error;
        await openJob(t, detailWith(), work: work);
        await openSheet(t);
        await t.tap(find.widgetWithText(FmwFilterChip, 'I have a bike'));
        await t.pump();
        await t.tap(find.widgetWithText(FmwButton, 'Send application'));
        await t.pumpAndSettle();
        expect(find.descendant(of: find.byType(ApplySheet), matching: find.text(words)), findsOneWidget);
        expect(t.widget<FmwFilterChip>(find.widgetWithText(FmwFilterChip, 'I have a bike')).selected, isTrue);
      });
    }

    testWidgets('ALREADY_APPLIED is a success with its own line', (t) async {
      final work = FakeWorkApi()..applyError = const ApiError(ApiErrorCode.alreadyApplied);
      await openJob(t, detailWith(), work: work);
      await openSheet(t);
      await t.tap(find.widgetWithText(FmwButton, 'Send application'));
      await t.pumpAndSettle();
      expect(find.text('Application sent'), findsOneWidget);
      expect(find.text('You already applied to this job.'), findsOneWidget);
    });

    testWidgets('JOB_NOT_FOUND closes the sheet and shows the unavailable screen', (t) async {
      final work = FakeWorkApi()..applyError = const ApiError(ApiErrorCode.jobNotFound);
      final (_, feed) = await openJob(t, detailWith(), work: work);
      await openSheet(t);
      feed.details.clear();
      await t.tap(find.widgetWithText(FmwButton, 'Send application'));
      await t.pumpAndSettle();
      expect(find.byType(ApplySheet), findsNothing);
      expect(find.text('This job is no longer available'), findsOneWidget);
    });

    testWidgets('SEEKER_PROFILE_REQUIRED opens the one-time setup', (t) async {
      final work = FakeWorkApi()..applyError = const ApiError(ApiErrorCode.seekerProfileRequired);
      await openJob(t, detailWith(), work: work);
      await openSheet(t);
      await t.tap(find.widgetWithText(FmwButton, 'Send application'));
      await t.pumpAndSettle();
      expect(find.byType(SetupScreen), findsOneWidget);
    });

    testWidgets('401 goes to the session path', (t) async {
      final backend = FakeBackend(me: testMe());
      final work = FakeWorkApi()..applyError = const ApiError(ApiErrorCode.unauthorized);
      await openJob(t, detailWith(), work: work, backend: backend);
      await openSheet(t);
      backend.getMeError = const ApiError(ApiErrorCode.unauthorized);
      await t.tap(find.widgetWithText(FmwButton, 'Send application'));
      await t.pumpAndSettle();
      expect(find.text('Continue with mobile number'), findsOneWidget);
    });

    testWidgets('"Not now" always closes and nothing is sent', (t) async {
      final work = FakeWorkApi();
      await openJob(t, detailWith(), work: work);
      await openSheet(t);
      await t.tap(find.widgetWithText(FmwFilterChip, 'I have a bike'));
      await t.pump();
      await t.tap(find.widgetWithText(FmwButton, 'Not now'));
      await t.pumpAndSettle();
      expect(find.byType(ApplySheet), findsNothing);
      expect(work.count('apply'), 0);
    });
  });

  group('withdraw (2.19.3)', () {
    testWidgets('confirm withdraws, says so and Apply comes back', (t) async {
      final work = FakeWorkApi(apps: [testApp()]);
      final (_, feed) = await openJob(t, detailWith(mine: mine(AppStatus.pending), open: false), work: work);
      await t.tap(find.widgetWithText(FmwButton, 'Withdraw application'));
      await t.pumpAndSettle();
      expect(find.text('Withdraw your application?'), findsOneWidget);
      expect(find.text('You can apply again if there is still room.'), findsOneWidget);
      feed.details['job-1'] = detailWith(mine: mine(AppStatus.withdrawn));
      await t.tap(find.widgetWithText(FmwButton, 'Withdraw'));
      await t.pumpAndSettle();
      expect(work.count('withdraw'), 1);
      expect(find.text('Application withdrawn.'), findsOneWidget);
      expect(button(t, 'Apply').onPressed, isNotNull);
    });

    testWidgets('a failure keeps the sheet and says what happened', (t) async {
      final work = FakeWorkApi()..withdrawError = const ApiError(ApiErrorCode.invalidState);
      await openJob(t, detailWith(mine: mine(AppStatus.pending), open: false), work: work);
      await t.tap(find.widgetWithText(FmwButton, 'Withdraw application'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FmwButton, 'Withdraw'));
      await t.pumpAndSettle();
      expect(find.text('This application has already changed.'), findsOneWidget);
      expect(find.byType(WithdrawSheet), findsOneWidget);
    });
  });

  testWidgets('200 percent: bar and sheet lay out and the buttons stay reachable', (t) async {
    for (final d in [
      detailWith(),
      detailWith(listing: ListingState.standbyOpen),
      detailWith(mine: mine(AppStatus.pending), open: false),
      detailWith(open: false),
    ]) {
      await openJob(t, d, textScale: 2.0, size: const Size(360, 700));
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    }
    await openJob(t, detailWith(), textScale: 2.0, size: const Size(360, 700));
    await openSheet(t);
    expect(t.takeException(), isNull);
    expect(find.widgetWithText(FmwButton, 'Send application'), findsOneWidget);
  });
}
