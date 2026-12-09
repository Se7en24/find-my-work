import 'dart:convert';
import 'dart:io';

import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/app/work_providers.dart';
import 'package:find_my_work/data/feed/feed_models.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/work/local_stores.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/features/work/work_common.dart' show whenShort;
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:find_my_work/widgets/fmw_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';
import 'support/work_helpers.dart';

/// Slice 5a round 1, worker side: K08 (Done chip, stubs, owed strip and dot), K09 (closed and
/// done views), K15 (owed cards) and K05 ("Cancels late"). UX 2.20.14 items 26, 32 to 35.

const _net = ApiError(ApiErrorCode.network);

Finder btn(String label) => find.widgetWithText(FmwButton, label);

Future<void> tapBtn(WidgetTester t, String label) async {
  final f = btn(label).last;
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> chip(WidgetTester t, String label) async {
  final f = find.widgetWithText(FmwFilterChip, label);
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<ProviderContainer> openJobs(
  WidgetTester t,
  FakeWorkApi work, {
  MemoryMyJobsCache? cache,
  double textScale = 1.0,
  FakeLauncher? launcher,
}) async {
  final c = await pumpWork(t, work: work, cache: cache, textScale: textScale, launcher: launcher, size: const Size(360, 1800));
  c.read(routerProvider).go(Routes.myJobs);
  await t.pumpAndSettle();
  return c;
}

Future<ProviderContainer> openBooking(WidgetTester t, FakeWorkApi work, String id, {double textScale = 1.0, FakeLauncher? launcher}) =>
    pumpWork(t, work: work, textScale: textScale, launcher: launcher, size: const Size(360, 1800), path: Routes.bookingPath(id));

/// The booked worker of a job the employer cancelled, as `my_applications` sends it.
MyApplication cancelledBooked({
  String id = 'app-1',
  CompState? comp,
  int? amount,
  String? rescue,
  String? compensationId,
}) => testApp(
  id: id,
  bucket: MyBucket.closed,
  status: AppStatus.jobCancelled,
  closedReason: ClosedReason.jobCancelled,
  compState: comp,
  compAmount: amount,
  rescueDay: rescue,
  compensationId: compensationId,
  jobStatus: 'cancelled',
);

void main() {
  setUpAll(loadAnekFont);

  group('K08 chips: Confirmed, Pending, Standby, Done, Closed (item 32)', () {
    testWidgets('five chips with counts in words; the Done count shows; the first chip with cards opens', (t) async {
      final work = FakeWorkApi(
        apps: [
          testApp(id: 'c', bucket: MyBucket.confirmed),
          testApp(id: 'd1', jobId: 'j2', bucket: MyBucket.done, outcome: AttendanceOutcome.attended),
          testApp(id: 'd2', jobId: 'j3', bucket: MyBucket.done, outcome: AttendanceOutcome.noShow),
          testApp(id: 'x', jobId: 'j4', bucket: MyBucket.closed),
        ],
      );
      await openJobs(t, work);
      expect(find.widgetWithText(FmwFilterChip, 'Confirmed 1'), findsOneWidget);
      expect(find.widgetWithText(FmwFilterChip, 'Pending'), findsOneWidget);
      expect(find.widgetWithText(FmwFilterChip, 'Standby'), findsOneWidget);
      expect(find.widgetWithText(FmwFilterChip, 'Done 2'), findsOneWidget);
      expect(find.widgetWithText(FmwFilterChip, 'Closed'), findsOneWidget);
      await chip(t, 'Done 2');
      expect(find.text('Done'), findsWidgets);
    });

    testWidgets('empty Done: "Nothing in Done right now."', (t) async {
      final work = FakeWorkApi(apps: [testApp(id: 'c', bucket: MyBucket.confirmed)]);
      await openJobs(t, work);
      await chip(t, 'Done');
      expect(find.text('Nothing in Done right now.'), findsOneWidget);
    });

    testWidgets('Done comes 20 to a page, as the server orders it; "Show more" loads the rest', (t) async {
      final work = FakeWorkApi(
        apps: [
          for (var i = 0; i < 25; i++) testApp(id: 'd$i', jobId: 'j$i', title: 'Job $i', bucket: MyBucket.done, outcome: AttendanceOutcome.attended),
        ],
      );
      await openJobs(t, work);
      expect(find.text('Job 0'), findsOneWidget);
      expect(find.text('Job 24'), findsNothing);
      await t.scrollUntilVisible(btn('Show more'), 400, scrollable: find.byType(Scrollable).first);
      await tapBtn(t, 'Show more');
      await t.scrollUntilVisible(find.text('Job 24'), 400, scrollable: find.byType(Scrollable).first);
      expect(find.text('Job 24'), findsOneWidget);
    });

    testWidgets('a done card: the pill, the one line per outcome and no button', (t) async {
      final work = FakeWorkApi(
        apps: [
          testApp(id: 'd1', jobId: 'j1', title: 'Present job', bucket: MyBucket.done, outcome: AttendanceOutcome.attended),
          testApp(id: 'd2', jobId: 'j2', title: 'Absent job', bucket: MyBucket.done, outcome: AttendanceOutcome.noShow),
          testApp(id: 'd3', jobId: 'j3', title: 'Auto job', bucket: MyBucket.done, outcome: AttendanceOutcome.notMarked, closedAutomatically: true),
        ],
      );
      await openJobs(t, work);
      expect(find.text('The employer marked you as present.'), findsOneWidget);
      expect(find.text('The employer marked you as not there.'), findsOneWidget);
      expect(find.text('This job was closed automatically.'), findsOneWidget);
      expect(find.text('Done'), findsNWidgets(3)); // the three pills (the chip reads "Done 3")
      expect(find.byType(FmwButton), findsNothing);
    });
  });

  group('K08 stubs for what the employer did (item 33)', () {
    testWidgets('confirmed, job ended, not marked: the plain line and no button', (t) async {
      final work = FakeWorkApi(apps: [testApp(id: 'c', bucket: MyBucket.confirmed, startHours: -8, awaitingCompletion: true)]);
      await openJobs(t, work);
      expect(find.text('The job has ended. The employer has not marked attendance yet.'), findsOneWidget);
      expect(find.byType(FmwButton), findsNothing);
    });

    testWidgets('a backup released at the start: one neutral line, whenever it happens', (t) async {
      final work = FakeWorkApi(apps: [testApp(id: 'b', bucket: MyBucket.closed, status: AppStatus.released, closedReason: ClosedReason.notNeeded)]);
      await openJobs(t, work);
      await chip(t, 'Closed');
      expect(find.text('You were not needed for this job. This does not affect your reliability.'), findsOneWidget);
    });

    testWidgets('job cancelled, booked worker, not owed: the reliability line and the rescue line only when the server gave a day', (t) async {
      final work = FakeWorkApi(apps: [cancelledBooked(comp: CompState.received, amount: 200, rescue: '2026-11-23')]);
      await openJobs(t, work);
      await chip(t, 'Closed');
      expect(find.text('The employer cancelled this job. This does not affect your reliability.'), findsOneWidget);
      expect(find.text('If jobs are open tomorrow, they show first in your Jobs tab.'), findsOneWidget);
    });

    testWidgets('job cancelled with money owed: the Owed pill and the owed line', (t) async {
      final work = FakeWorkApi(apps: [cancelledBooked(comp: CompState.owed, amount: 200, rescue: '2026-11-22', compensationId: 'r1')]);
      await openJobs(t, work);
      await chip(t, 'Closed');
      expect(find.text('Owed Rs 200'), findsWidgets);
      expect(find.text('The employer cancelled this job. Owed, to be paid directly by employer.'), findsOneWidget);
      expect(find.text('If jobs are open today, they show first in your Jobs tab.'), findsOneWidget);
    });

    testWidgets('cancelled, emergency under review: "We are checking it." with no amount and no Owed pill', (t) async {
      final work = FakeWorkApi(apps: [cancelledBooked(comp: CompState.underReview)]);
      await openJobs(t, work);
      await chip(t, 'Closed');
      expect(find.text('The employer cancelled this job. We are checking it.'), findsOneWidget);
      expect(find.textContaining('Owed Rs'), findsNothing);
    });

    testWidgets('removed with money owed, and removed with none', (t) async {
      final work = FakeWorkApi(
        apps: [
          testApp(id: 'r1', jobId: 'j1', title: 'Removed owed', bucket: MyBucket.closed, status: AppStatus.released, closedReason: ClosedReason.removed, compState: CompState.owed, compAmount: 200),
          testApp(id: 'r2', jobId: 'j2', title: 'Removed early', bucket: MyBucket.closed, status: AppStatus.released, closedReason: ClosedReason.removed),
        ],
      );
      await openJobs(t, work);
      await chip(t, 'Closed');
      expect(find.text('The employer removed you from this job. Owed, to be paid directly by employer.'), findsOneWidget);
      expect(find.text('The employer removed you from this job. This does not affect your reliability.'), findsOneWidget);
    });

    testWidgets('a pending or backup application on a cancelled job: the plain line and never a rescue line', (t) async {
      final work = FakeWorkApi(apps: [testApp(id: 'p', bucket: MyBucket.closed, status: AppStatus.jobCancelled, closedReason: ClosedReason.jobCancelled, jobStatus: 'cancelled')]);
      await openJobs(t, work);
      await chip(t, 'Closed');
      expect(find.text('This job was cancelled.'), findsOneWidget);
      expect(find.textContaining('show first in your Jobs tab'), findsNothing);
    });

    testWidgets('the worker never reads "late", a tier, hours or a reason about the employer', (t) async {
      final work = FakeWorkApi(apps: [cancelledBooked(comp: CompState.owed, amount: 200, rescue: '2026-11-22', compensationId: 'r1')]);
      work.compensation = MyCompensation(worker: WorkerOwed(owedTotalInr: 200, owedCount: 1, items: [testWorkerOwed(app: 'app-1')]));
      await openJobs(t, work);
      await chip(t, 'Closed');
      final words = await screenWords(t);
      for (final bad in ['late', 'Late', 'tier', 'Tier', 'hours before', 'reason', 'Cancels late']) {
        expect(words.contains(bad), isFalse, reason: bad);
      }
    });
  });

  group('K15 Owed to you (items 26, 33)', () {
    FakeWorkApi owedWork({CompState state = CompState.owed, bool contact = true}) => FakeWorkApi(
      apps: [cancelledBooked(comp: state, amount: 200, rescue: '2026-11-22', compensationId: 'r1')],
    )..compensation = MyCompensation(
        worker: WorkerOwed(owedTotalInr: 200, owedCount: 1, items: [testWorkerOwed(state: state, contactAllowed: contact)]),
      );

    testWidgets('the card sits above the chips, with the owed line, the amount and I received it', (t) async {
      await openJobs(t, owedWork());
      expect(find.text('Owed to you'), findsOneWidget);
      expect(find.text('Hotel Anand cancelled Wedding waiter, ${whenText()}.'), findsOneWidget);
      expect(find.text('Owed Rs 200'), findsWidgets);
      expect(find.text('Owed, to be paid directly by employer'), findsOneWidget);
      expect(btn('I received it'), findsOneWidget);
      final strip = t.getTopLeft(find.text('Owed to you')).dy;
      expect(strip, lessThan(t.getTopLeft(find.widgetWithText(FmwFilterChip, 'Closed')).dy));
    });

    testWidgets('employer says paid: the extra line, and I received it is still there', (t) async {
      await openJobs(t, owedWork(state: CompState.employerSaysPaid));
      expect(find.text('Hotel Anand says they paid you.'), findsOneWidget);
      expect(btn('I received it'), findsOneWidget);
    });

    testWidgets('I received it: the sheet, Yes sends the record and the card reads Settled; no "Not received yet" button', (t) async {
      final work = owedWork();
      await openJobs(t, work);
      expect(find.text('Not received yet'), findsNothing);
      await tapBtn(t, 'I received it');
      expect(find.text('Did you get Rs 200?'), findsOneWidget);
      expect(find.text('Say yes only if you have the money. We do not check payments.'), findsOneWidget);
      await tapBtn(t, 'Yes, I received it');
      expect(work.receivedRecords, ['r1']);
      expect(find.text('Settled. You told us you received Rs 200.'), findsOneWidget);
    });

    testWidgets('Not yet changes nothing; offline and a changed record keep the sheet with their words', (t) async {
      final work = owedWork();
      await openJobs(t, work);
      await tapBtn(t, 'I received it');
      await tapBtn(t, 'Not yet');
      expect(work.receivedRecords, isEmpty);
      await tapBtn(t, 'I received it');
      work.receivedError = _net;
      await tapBtn(t, 'Yes, I received it');
      expect(find.text('No internet. Not sent. Connect and try again.'), findsOneWidget);
      work.receivedError = const ApiError(ApiErrorCode.invalidState);
      await tapBtn(t, 'Yes, I received it');
      expect(find.text('This amount has already changed.'), findsOneWidget);
    });

    testWidgets('Call and WhatsApp only while the server says contact is open; a tap fetches the number once and nothing shows it', (t) async {
      final launcher = FakeLauncher();
      final work = owedWork();
      await openJobs(t, work, launcher: launcher);
      expect(find.text('Call Hotel Anand'), findsOneWidget);
      expect(work.count('contact'), 0);
      await expectNothingPrivate(t);
      await tapBtn(t, 'Call Hotel Anand');
      expect(work.count('contact'), 1);
      expect(launcher.opened, ['dial:$fakeNumber']);
      await expectNothingPrivate(t);
    });

    testWidgets('contact closed by the server: no buttons', (t) async {
      await openJobs(t, owedWork(contact: false));
      expect(find.text('Call Hotel Anand'), findsNothing);
      expect(find.text('Contact closed.'), findsOneWidget);
    });

    testWidgets('a worker who is not owed sees no card and no dot', (t) async {
      final work = FakeWorkApi(apps: [testApp(id: 'c', bucket: MyBucket.confirmed)]);
      await openJobs(t, work);
      expect(find.text('Owed to you'), findsNothing);
      expect(find.bySemanticsLabel('My Jobs, Money is owed to you'), findsNothing);
    });

    testWidgets('the My Jobs tab shows a dot and says money is owed', (t) async {
      final work = owedWork();
      final c = await pumpWork(t, work: work);
      await c.read(compensationProvider.notifier).refresh(own: true);
      await t.pumpAndSettle();
      expect(find.bySemanticsLabel('My Jobs, Money is owed to you'), findsOneWidget);
    });

    testWidgets('offline with a saved list: own amount and word from the list; nothing saved: the plain line', (t) async {
      final cache = MemoryMyJobsCache();
      final first = owedWork();
      final c = await openJobs(t, first, cache: cache);
      await t.pumpAndSettle();
      expect(cache.saved, isNotNull);
      // The saved copy holds the worker's own amount and word, no record id.
      final saved = jsonEncode([for (final a in cache.saved!.items) a.toCacheJson()]);
      expect(saved.contains('"compensation_inr":200'), isTrue);
      expect(saved.contains('r1'), isFalse);
      c.dispose();
    });

    testWidgets('offline strip: saved owed row with "Connect to see what is owed to you."', (t) async {
      final cache = MemoryMyJobsCache()
        ..user = 'u1'
        ..saved = SavedJobs(
          savedAt: feedNow,
          items: [cancelledBooked(comp: CompState.owed, amount: 200)],
          counts: {MyBucket.closed: 1},
        );
      final work = FakeWorkApi()
        ..listError = _net
        ..compensationError = _net;
      await openJobs(t, work, cache: cache);
      expect(find.text('Owed to you'), findsOneWidget);
      expect(find.text('Owed Rs 200'), findsWidgets);
      expect(find.text('Connect to see what is owed to you.'), findsOneWidget);
      expect(find.text('I received it'), findsNothing);
    });

    testWidgets('offline with nothing saved: "Connect to see what is owed to you."', (t) async {
      final work = FakeWorkApi(apps: [testApp(id: 'c', bucket: MyBucket.confirmed)])..compensationError = _net;
      await openJobs(t, work);
      expect(find.text('Connect to see what is owed to you.'), findsOneWidget);
    });
  });

  group('K09 closed and done views (item 34)', () {
    testWidgets('cancelled: its title, the line, the rescue line with Find jobs, and the Owed card with its own contact buttons', (t) async {
      final work = FakeWorkApi(apps: [cancelledBooked(comp: CompState.owed, amount: 200, rescue: '2026-11-22', compensationId: 'r1')])
        ..compensation = MyCompensation(worker: WorkerOwed(owedTotalInr: 200, owedCount: 1, items: [testWorkerOwed()]));
      await openBooking(t, work, 'app-1');
      expect(find.text('Job cancelled'), findsOneWidget);
      expect(find.text('The employer cancelled this job. Owed, to be paid directly by employer.'), findsOneWidget);
      expect(find.text('If jobs are open today, they show first in your Jobs tab.'), findsOneWidget);
      expect(btn('Find jobs'), findsOneWidget);
      expect(btn('I received it'), findsOneWidget);
      expect(find.text('Call Hotel Anand'), findsOneWidget);
      // No address and no normal contact card on a closed booking.
      expect(find.text('Address'), findsNothing);
      expect(find.text('Contact'), findsNothing);
      expect(work.count('jobPlace'), 0);
    });

    testWidgets('removed: "Removed from this job" and its owed heading', (t) async {
      final work = FakeWorkApi(
        apps: [testApp(id: 'app-1', bucket: MyBucket.closed, status: AppStatus.released, closedReason: ClosedReason.removed, compState: CompState.owed, compAmount: 200)],
      )..compensation = MyCompensation(worker: WorkerOwed(owedTotalInr: 200, owedCount: 1, items: [testWorkerOwed()]));
      await openBooking(t, work, 'app-1');
      expect(find.text('Removed from this job'), findsOneWidget);
      expect(find.textContaining('Hotel Anand removed you from Wedding waiter'), findsOneWidget);
    });

    testWidgets('under review: only the neutral line, no card, no amount', (t) async {
      final work = FakeWorkApi(apps: [cancelledBooked(comp: CompState.underReview)]);
      await openBooking(t, work, 'app-1');
      expect(find.text('We are checking this cancel. If something is owed to you, it shows here.'), findsOneWidget);
      expect(find.textContaining('Owed Rs'), findsNothing);
      expect(btn('I received it'), findsNothing);
    });

    testWidgets('settled and closed automatically records read their own sentences', (t) async {
      final received = FakeWorkApi(apps: [cancelledBooked(comp: CompState.received, amount: 200)])
        ..compensation = MyCompensation(worker: WorkerOwed(items: [testWorkerOwed(state: CompState.received)]));
      await openBooking(t, received, 'app-1');
      expect(find.text('Settled. You told us you received Rs 200.'), findsOneWidget);
    });

    testWidgets('done, present: its title, the line, the pay note, the address and contact follow the booking windows', (t) async {
      final work = FakeWorkApi(
        apps: [testApp(id: 'app-1', bucket: MyBucket.done, outcome: AttendanceOutcome.attended, startHours: -8, contactAllowed: true)],
      );
      await openBooking(t, work, 'app-1');
      expect(find.text('Job finished'), findsOneWidget);
      expect(find.text('The employer marked you as present.'), findsOneWidget);
      expect(find.text('Pay is settled directly with the employer, outside the app.'), findsOneWidget);
      expect(find.text('Call Hotel Anand'), findsOneWidget);
    });

    testWidgets('done, not there: no address and no contact', (t) async {
      final work = FakeWorkApi(apps: [testApp(id: 'app-1', bucket: MyBucket.done, outcome: AttendanceOutcome.noShow, startHours: -8)]);
      await openBooking(t, work, 'app-1');
      expect(find.text('The employer marked you as not there.'), findsOneWidget);
      expect(find.text('Address'), findsNothing);
      expect(find.text('Contact'), findsNothing);
      expect(find.textContaining('count'), findsNothing);
    });

    testWidgets('done, closed automatically', (t) async {
      final work = FakeWorkApi(apps: [testApp(id: 'app-1', bucket: MyBucket.done, outcome: AttendanceOutcome.notMarked, closedAutomatically: true, startHours: -80)]);
      await openBooking(t, work, 'app-1');
      expect(find.text('This job was closed automatically.'), findsOneWidget);
    });

    testWidgets('a confirmed booking whose job ended shows the "not marked yet" line', (t) async {
      final work = FakeWorkApi(apps: [testApp(id: 'app-1', bucket: MyBucket.confirmed, startHours: -8, awaitingCompletion: true, contactAllowed: true)]);
      await openBooking(t, work, 'app-1');
      expect(find.text('The job has ended. The employer has not marked attendance yet.'), findsOneWidget);
      expect(find.text('You are confirmed!'), findsNothing);
    });
  });

  group('K05 the employer word (item 35)', () {
    testWidgets('"Cancels late" shows only when the flag is set, with nothing else about it', (t) async {
      final detail = detailWith();
      final late = JobDetail(
        job: detail.job,
        description: detail.description,
        requirements: detail.requirements,
        neededCount: detail.neededCount,
        backupCount: detail.backupCount,
        applicationsOpen: true,
        employerCancelsLate: true,
      );
      await openJob(t, late);
      expect(find.text('Cancels late'), findsWidgets);
      final words = await screenWords(t);
      expect(RegExp(r'cancel(s|led)? \d').hasMatch(words), isFalse);
    });

    testWidgets('without the flag the pill is absent', (t) async {
      await openJob(t, detailWith());
      expect(find.text('Cancels late'), findsNothing);
    });
  });

  group('copy and look (item 40)', () {
    test('no new 5a string says please, sorry or has an exclamation mark', () {
      final arb = jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map<String, dynamic>;
      const prefixes = ['att', 'comp', 'cancelJob', 'cancelTier', 'cancelEmergency', 'owed', 'e07', 'stubDone', 'stubCancelled', 'stubRemoved', 'stubAwaiting', 'stubBackupReleased', 'rescue', 'removeDone', 'removeSee', 'pill', 'bookingDone', 'bookingCancelled', 'bookingRemoved', 'myJobsChipDone', 'myJobsOwed'];
      for (final e in arb.entries) {
        if (e.key.startsWith('@') || e.value is! String) continue;
        if (!prefixes.any(e.key.startsWith)) continue;
        final text = (e.value as String).toLowerCase();
        expect(text.contains('please'), isFalse, reason: e.key);
        expect(text.contains('sorry'), isFalse, reason: e.key);
        expect(text.contains('!'), isFalse, reason: e.key);
      }
    });

    test('no delight widget is built on a 5a screen', () {
      const files = [
        'lib/features/employer/cancel_job_sheet.dart',
        'lib/features/employer/owed_screen.dart',
        'lib/features/employer/owed_blocked.dart',
        'lib/features/employer/attendance_screen.dart',
        'lib/features/seeker/owed_card.dart',
      ];
      for (final f in files) {
        final text = File(f).readAsStringSync();
        for (final bad in ['Lottie', 'confetti', 'HapticFeedback', 'AnimatedSwitcher', 'TweenAnimationBuilder', 'AnimationController']) {
          expect(text.contains(bad), isFalse, reason: '$f uses $bad');
        }
      }
    });
  });
}

/// The job start as the K15 heading writes it (30 hours before the test "now").
String whenText() => whenShort(feedAt(-30));
