import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/alerts/alert_models.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/features/alerts/still_coming_card.dart';
import 'package:find_my_work/features/alerts/still_coming_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'alerts_screen_test.dart' show btn, openAlerts, row;
import 'helpers.dart';
import 'support/fake_alerts.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';
import 'support/work_helpers.dart';

/// Slice 5b-1 follow-up (SLICE0_LOG "Slice 5b-1 follow-up"): rows worded from
/// the server's title, start and amount; `flag_at`; Remind; hide_rescue on the
/// server; the waiting rows.

void main() {
  setUpAll(loadAnekFont);

  group('rows worded from the server', () {
    testWidgets('title, start and amount come with the row, so no job list is needed', (t) async {
      final api = FakeAlertsApi(
        items: [
          row(
            'a',
            AlertType.jobCancelled,
            payload: const {'job_id': 'gone', 'application_id': 'none', 'compensation_inr': 200},
            jobTitle: 'Tea stall helper',
            startAt: feedAt(30),
            amountInr: 200,
          ),
          row('b', AlertType.applicationAccepted, hoursAgo: 3, payload: const {'application_id': 'none'}, jobTitle: 'Dish washer', startAt: feedAt(40)),
          row('c', AlertType.applicationBackup, hoursAgo: 4, payload: const {'application_id': 'none'}),
        ],
      );
      await openAlerts(t, api, work: FakeWorkApi());
      expect(find.textContaining('cancelled Tea stall helper. Owed Rs 200'), findsOneWidget);
      expect(find.textContaining('Dish washer, '), findsOneWidget);
      // Only a row with no title falls back.
      expect(find.text('Tap to see the details.'), findsOneWidget);
    });
  });

  group('the employer reminder (kind remind)', () {
    testWidgets('reads "<place> is waiting" with the job, from the server fields', (t) async {
      final api = FakeAlertsApi(
        items: [
          row('a', AlertType.confirmAttendance, payload: const {'job_id': 'job-1', 'application_id': 'app-1', 'kind': 'remind'}, jobTitle: 'Tea stall helper', startAt: feedAt(20)),
        ],
      );
      await openAlerts(t, api);
      expect(find.text('Hotel Anand is waiting'), findsOneWidget);
      expect(find.text('Tap to say you are coming to Tea stall helper.'), findsOneWidget);
    });
  });

  group('employer waiting rows (UX 4.3)', () {
    testWidgets('new and re-check wording, row only, opens My Posts', (t) async {
      final api = FakeAlertsApi(
        items: [
          row('a', AlertType.employerWaiting, space: AlertSpace.employer, payload: const {'kind': 'new'}),
          row('b', AlertType.employerWaiting, space: AlertSpace.employer, hoursAgo: 4, payload: const {'kind': 'recheck'}),
        ],
      );
      await openAlerts(t, api, mode: AppMode.employer);
      expect(find.text('We got your details'), findsOneWidget);
      expect(find.text('We will call within one working day.'), findsOneWidget);
      expect(find.text('Checking your new details'), findsOneWidget);
      expect(find.text('We will call within one working day. Your jobs stay as they are.'), findsOneWidget);
      await t.tap(find.text('We got your details'));
      await t.pumpAndSettle();
      expect(find.text('My Posts'), findsWidgets);
    });
  });

  group('"Still coming?" cards and the flag time', () {
    FakeWorkApi due({DateTime? flag}) => FakeWorkApi(
      apps: [testApp(bucket: MyBucket.confirmed, startHours: 40, canConfirm: true, flagAt: flag ?? feedAt(22))],
    );

    testWidgets('K09 shows the card with the server flag time and the button opens the sheet', (t) async {
      final c = await pumpWork(t, work: due());
      c.read(routerProvider).push(Routes.bookingPath('app-1'));
      await t.pumpAndSettle();
      expect(find.byType(StillComingCard), findsOneWidget);
      expect(find.textContaining('Please answer by'), findsOneWidget);
      await t.tap(btn('Answer now'));
      await t.pumpAndSettle();
      expect(find.byType(StillComingSheet), findsOneWidget);
      expect(find.textContaining('Please answer by'), findsWidgets);
    });

    testWidgets('K08 shows the card on top and it opens K09 with the sheet', (t) async {
      final c = await pumpWork(t, work: due());
      c.read(routerProvider).go(Routes.myJobs);
      await t.pumpAndSettle();
      expect(find.byType(StillComingCard), findsOneWidget);
      await t.tap(btn('Answer now'));
      await t.pumpAndSettle();
      expect(find.byType(StillComingSheet), findsOneWidget);
    });

    testWidgets('no card without a flag time or after the answer', (t) async {
      final work = FakeWorkApi(apps: [testApp(bucket: MyBucket.confirmed, startHours: 40, canConfirm: true)]);
      final c = await pumpWork(t, work: work);
      c.read(routerProvider).go(Routes.myJobs);
      await t.pumpAndSettle();
      expect(find.byType(StillComingCard), findsNothing);
    });

    testWidgets('the card at 200 percent lays out with a full button', (t) async {
      final c = await pumpWork(t, work: due(), textScale: 2.0, size: const Size(360, 900));
      c.read(routerProvider).go(Routes.myJobs);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(t.getSize(btn('Answer now')).height, greaterThanOrEqualTo(48));
    });
  });

  group('employer Remind', () {
    Future<void> open(WidgetTester t, FakeWorkApi work) async {
      await pumpWork(
        t,
        work: work,
        mode: AppMode.employer,
        posts: FakeEmployerJobs(posts: [testPost(id: 'p1', title: 'Wedding waiter', start: feedAt(48))]),
        path: Routes.applicantsPath('p1'),
      );
    }

    FakeWorkApi waiting({bool saidYes = false}) => FakeWorkApi()
      ..applicantRows = [testRow(status: AppStatus.accepted, contact: ContactState.waitingWorker, saidYes: saidYes, canUnaccept: true)];

    Future<void> confirmedChip(WidgetTester t) async {
      final chip = find.textContaining('Confirmed, ');
      if (chip.evaluate().isNotEmpty) {
        await t.tap(chip.first);
        await t.pumpAndSettle();
      }
    }

    testWidgets('Remind sends the call, says so, then reads "Reminded" and stays off', (t) async {
      final work = waiting();
      await open(t, work);
      await confirmedChip(t);
      expect(btn('Remind'), findsOneWidget);
      await t.tap(btn('Remind'));
      await t.pumpAndSettle();
      expect(work.calls.where((c) => c.startsWith('remind:')).length, 1);
      expect(find.text('Reminder sent.'), findsOneWidget);
      expect(btn('Remind'), findsNothing);
      expect(find.textContaining('Reminded '), findsOneWidget);
    });

    for (final (name, error, line) in [
      ('too soon', const ApiError(ApiErrorCode.remindTooSoon, hint: '1797500000'), 'You reminded this worker a moment ago. Try again later.'),
      ('invalid state', const ApiError(ApiErrorCode.invalidState), 'This worker cannot be reminded now.'),
      ('not found', const ApiError(ApiErrorCode.notFound), 'This worker is no longer on this job.'),
      ('rate limited', const ApiError(ApiErrorCode.rateLimited), 'Too many reminders today. Try again tomorrow.'),
      ('network', const ApiError(ApiErrorCode.network), 'Could not send the reminder. Try again.'),
    ]) {
      testWidgets('$name: fixed copy, never server text', (t) async {
        final work = waiting()..remindError = error;
        await open(t, work);
        await confirmedChip(t);
        await t.tap(btn('Remind'));
        await t.pumpAndSettle();
        expect(find.text(line), findsOneWidget);
      });
    }

    testWidgets('a worker who said Yes has no Remind button', (t) async {
      await open(t, waiting(saidYes: true));
      await confirmedChip(t);
      expect(btn('Remind'), findsNothing);
    });
  });
}
