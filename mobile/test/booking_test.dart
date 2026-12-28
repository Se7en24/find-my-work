import 'dart:async';
import 'dart:convert';

import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/app/work_providers.dart';
import 'package:find_my_work/core/secure_window.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/features/seeker/booking_screen.dart';
import 'package:find_my_work/features/seeker/cancel_booking_sheet.dart';
import 'package:find_my_work/features/work/contact_buttons.dart';
import 'package:find_my_work/features/work/work_common.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';
import 'support/work_helpers.dart';

const _net = ApiError(ApiErrorCode.network);

MyApplication confirmed({bool canConfirm = true, DateTime? confirmedAt, bool allowed = true, bool held = false}) => testApp(
  bucket: MyBucket.confirmed,
  canConfirm: canConfirm,
  confirmedAt: confirmedAt,
  contactAllowed: allowed,
  underReview: held,
);

Future<ProviderContainer> openBooking(
  WidgetTester t,
  FakeWorkApi work, {
  FakeLauncher? launcher,
  String id = 'app-1',
  double textScale = 1.0,
  Size size = const Size(360, 1800),
}) => pumpWork(t, work: work, launcher: launcher, textScale: textScale, size: size, path: Routes.bookingPath(id));

Finder btn(String label) => find.widgetWithText(FmwButton, label);

void main() {
  setUpAll(loadAnekFont);

  group('K09 and "Yes, I\'m coming" (item 12)', () {
    testWidgets('before and after Yes; the second state has no button', (t) async {
      final work = FakeWorkApi(apps: [confirmed()]);
      await openBooking(t, work);
      expect(find.text('You are confirmed!'), findsOneWidget);
      expect(find.text('Tap to tell the employer you are coming. Some employers see your number only after you tap.'), findsOneWidget);
      await t.tap(btn("Yes, I'm coming"));
      await t.pumpAndSettle();
      expect(work.count('confirm'), 1);
      expect(btn("Yes, I'm coming"), findsNothing);
      expect(find.textContaining('You told the employer you are coming.'), findsOneWidget);
    });

    testWidgets('offline: the line, nothing changes', (t) async {
      final work = FakeWorkApi(apps: [confirmed()])..confirmError = _net;
      await openBooking(t, work);
      await t.tap(btn("Yes, I'm coming"));
      await t.pumpAndSettle();
      expect(find.text('No internet. Not sent. Connect and try again.'), findsOneWidget);
      expect(btn("Yes, I'm coming"), findsOneWidget);
    });

    testWidgets('a state error refreshes into Closed with the neutral line', (t) async {
      final work = FakeWorkApi(apps: [confirmed()])..confirmError = const ApiError(ApiErrorCode.notFound);
      await openBooking(t, work);
      work.apps = [testApp(bucket: MyBucket.closed, status: AppStatus.released)];
      await t.tap(btn("Yes, I'm coming"));
      await t.pumpAndSettle();
      expect(find.text('The employer removed you from this job. This does not affect your reliability.'), findsOneWidget);
      expect(find.byType(ContactButtons), findsNothing);
    });

    testWidgets('item 15: a promoted backup sees Yes and Cancel; a standby sees neither', (t) async {
      await openBooking(t, FakeWorkApi(apps: [testApp(bucket: MyBucket.confirmed, canConfirm: true, movedUp: true)]));
      expect(find.text('A place opened and you moved up.'), findsOneWidget);
      expect(btn("Yes, I'm coming"), findsOneWidget);
      expect(btn('Cancel my booking'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await openBooking(t, FakeWorkApi(apps: [testApp(bucket: MyBucket.standby)]));
      expect(find.text('Contact opens if a place opens for you.'), findsOneWidget);
      expect(btn("Yes, I'm coming"), findsNothing);
      expect(btn('Cancel my booking'), findsNothing);
      expect(btn('Leave standby'), findsOneWidget);
    });
  });

  group('address block (items 13 and 16)', () {
    testWidgets('confirmed: real name, address and Directions; the window is secure', (t) async {
      final work = FakeWorkApi(apps: [confirmed()]);
      final launcher = FakeLauncher();
      await openBooking(t, work, launcher: launcher);
      expect(find.text('Main Road, Near the bus stand'), findsOneWidget);
      expect(find.text('Hotel Anand'), findsWidgets);
      expect(SecureWindow.holders, greaterThan(0));
      await t.tap(btn('Directions'));
      await t.pumpAndSettle();
      expect(launcher.opened, ['directions:9.59,76.52']);
    });

    testWidgets('after the window the server refuses: "Address hidden."', (t) async {
      final work = FakeWorkApi(apps: [confirmed()])..placeError = const ApiError(ApiErrorCode.notAccepted);
      await openBooking(t, work);
      expect(find.text('Address hidden.'), findsOneWidget);
      expect(find.textContaining('Main Road'), findsNothing);
    });

    testWidgets('offline: "Connect to see the address and contact details." with Retry', (t) async {
      final work = FakeWorkApi(apps: [confirmed()])..placeError = _net;
      await openBooking(t, work);
      expect(find.text('Connect to see the address and contact details.'), findsOneWidget);
    });

    testWidgets('pending, standby and closed never ask for the address', (t) async {
      for (final bucket in [MyBucket.pending, MyBucket.standby, MyBucket.closed]) {
        final work = FakeWorkApi(apps: [testApp(bucket: bucket)]);
        await openBooking(t, work);
        expect(find.text('Address'), findsNothing, reason: bucket.name);
        expect(find.byType(ContactButtons), findsNothing, reason: bucket.name);
        expect(work.count('jobPlace'), 0, reason: bucket.name);
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a held job hides address and contact with no reason', (t) async {
      final work = FakeWorkApi(apps: [confirmed(held: true, allowed: false)]);
      await openBooking(t, work);
      expect(find.text('Address'), findsNothing);
      expect(find.text('Contact is not available right now.'), findsOneWidget);
      expect(find.textContaining('review'), findsNothing);
      expect(work.count('jobPlace'), 0);
    });

    testWidgets('an application that is not mine is the unavailable screen', (t) async {
      await openBooking(t, FakeWorkApi(), id: 'nope');
      expect(find.text('This job is no longer available'), findsOneWidget);
    });
  });

  group('contact card (item 14)', () {
    testWidgets('nothing is fetched or shown until a tap; the tap fetches once and keeps nothing', (t) async {
      final work = FakeWorkApi(apps: [confirmed()]);
      final launcher = FakeLauncher();
      await openBooking(t, work, launcher: launcher);
      expect(btn('Call Hotel Anand'), findsOneWidget);
      expect(btn('WhatsApp Hotel Anand'), findsOneWidget);
      expect(find.textContaining('You can call until'), findsOneWidget);
      expect(find.text('Use this number only for this job.'), findsOneWidget);
      expect(work.count('contact'), 0);
      await expectNothingPrivate(t);
      await t.tap(btn('Call Hotel Anand'));
      await t.pumpAndSettle();
      expect(work.count('contact'), 1);
      expect(launcher.opened, ['dial:$fakeNumber']);
      await expectNothingPrivate(t);
      await t.tap(btn('WhatsApp Hotel Anand'));
      await t.pumpAndSettle();
      expect(work.count('contact'), 2, reason: 'one fetch (one audit row) per tap');
      expect(launcher.opened.last, 'whatsapp:https://wa.me/919999900077');
    });

    testWidgets('a ring on the tapped button only; slow after 8 seconds', (t) async {
      final work = FakeWorkApi(apps: [confirmed()])..holdContact = Completer();
      await openBooking(t, work);
      await t.tap(btn('Call Hotel Anand'));
      await t.pump();
      expect(t.widget<FmwButton>(btn('Call Hotel Anand')).loading, isTrue);
      expect(t.widget<FmwButton>(btn('WhatsApp Hotel Anand')).loading, isFalse);
      await t.pump(const Duration(seconds: 9));
      expect(find.text('Taking longer than usual.'), findsOneWidget);
      work.holdContact!.complete();
      await t.pumpAndSettle();
    });

    testWidgets('the phone cannot open: the one sheet that writes the number, secure, not spoken, with Copy', (t) async {
      final copied = <String>[];
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied.add((call.arguments as Map)['text'] as String);
        return null;
      });
      addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final launcher = FakeLauncher()..succeed = false;
      await openBooking(t, FakeWorkApi(apps: [confirmed()]), launcher: launcher);
      await t.tap(btn('Call Hotel Anand'));
      await t.pumpAndSettle();
      expect(find.byType(ContactFallbackSheet), findsOneWidget);
      expect(find.text('We could not open the phone app. The number is $fakeNumber.'), findsOneWidget);
      final h = t.ensureSemantics();
      await t.pump();
      for (final node in find.semantics.byPredicate((_) => true).evaluate()) {
        expect(node.getSemanticsData().label.contains('9999900077'), isFalse);
      }
      h.dispose();
      await t.tap(btn('Copy number'));
      await t.pumpAndSettle();
      expect(copied, [fakeNumber]);
      expect(find.byType(ContactFallbackSheet), findsNothing);
      expect(find.textContaining('9999900077'), findsNothing);
    });

    for (final (name, error, words) in [
      ('denied', const ApiError(ApiErrorCode.notAccepted), 'Contact is not available now.'),
      ('window closed', const ApiError(ApiErrorCode.contactExpired), 'Contact is not available now.'),
      ('offline', _net, 'No internet. Connect and try again.'),
      ('reveal cap', const ApiError(ApiErrorCode.rateLimited), 'You have tried this too many times today. Try again tomorrow.'),
      ('server', const ApiError(ApiErrorCode.server), 'We could not load the contact details. Try again.'),
    ]) {
      testWidgets('fetch $name: the inline line', (t) async {
        final launcher = FakeLauncher();
        await openBooking(t, FakeWorkApi(apps: [confirmed()])..contactError = error, launcher: launcher);
        await t.tap(btn('Call Hotel Anand'));
        await t.pumpAndSettle();
        expect(find.text(words), findsOneWidget);
        expect(launcher.opened, isEmpty);
      });
    }

    testWidgets('past 48 hours after the job: "Contact closed." and no buttons', (t) async {
      final old = testApp(bucket: MyBucket.closed, status: AppStatus.accepted, startHours: -80, contactAllowed: false);
      await openBooking(t, FakeWorkApi(apps: [old]));
      expect(find.text('Contact closed. Phone numbers are shared only until 48 hours after the job.'), findsOneWidget);
      expect(find.byType(ContactButtons), findsNothing);
    });
  });

  group('K13 cancel my booking (items 17 and 18)', () {
    Future<void> openSheet(WidgetTester t, FakeWorkApi work) async {
      await openBooking(t, work);
      await t.tap(btn('Cancel my booking'));
      await t.pumpAndSettle();
      expect(find.byType(CancelBookingSheet), findsOneWidget);
    }

    testWidgets('early: the server kind, the deadline and the general excused line', (t) async {
      final work = FakeWorkApi(apps: [confirmed()])..preview = CancelPreview(kind: 'early', lateFrom: feedAt(3));
      await openSheet(t, work);
      expect(find.text('More than 24 hours away. This is an early cancel. Your reliability drops a little.'), findsOneWidget);
      expect(find.textContaining('Cancel before Sun 2:30'), findsOneWidget);
      expect(find.textContaining('to count as early.'), findsOneWidget);
      expect(find.text('Your first cancel in any 30 days does not count against you.'), findsOneWidget);
    });

    testWidgets('late and excused', (t) async {
      final work = FakeWorkApi(apps: [confirmed()])..preview = const CancelPreview(kind: 'late', wouldBeExcused: true);
      await openSheet(t, work);
      expect(find.textContaining('This is a late cancel.'), findsOneWidget);
      expect(find.text('This is your first cancel in 30 days. It will not count against you.'), findsOneWidget);
      expect(find.textContaining('to count as early'), findsNothing);
    });

    testWidgets('free (just confirmed): its own line', (t) async {
      final work = FakeWorkApi(apps: [confirmed()])..preview = const CancelPreview(kind: 'free');
      await openSheet(t, work);
      expect(find.textContaining('You can cancel now without affecting your reliability.'), findsOneWidget);
    });

    testWidgets('the read fails: the plain warning, and cancel still works', (t) async {
      final work = FakeWorkApi(apps: [confirmed()])..previewError = const ApiError(ApiErrorCode.server);
      await openSheet(t, work);
      expect(find.text('If you cancel less than 24 hours before the start, it counts as a late cancel.'), findsOneWidget);
      await t.tap(find.text('Transport problem'));
      await t.pump();
      await t.tap(btn('Cancel booking'));
      await t.pumpAndSettle();
      expect(work.count('withdraw'), 1);
    });

    testWidgets('a reason is required, two reasons add "We will review this.", a scrim tap does not close', (t) async {
      final work = FakeWorkApi(apps: [confirmed()]);
      await openSheet(t, work);
      expect(t.widget<FmwButton>(btn('Cancel booking')).onPressed, isNull);
      expect(find.text('Choose a reason to continue.'), findsOneWidget);
      await t.tap(find.text('Got another job'));
      await t.pump();
      expect(find.text('We will review this.'), findsNothing);
      for (final reason in ['Medical or family emergency', 'I feel unsafe']) {
        await t.tap(find.text(reason));
        await t.pump();
        expect(find.text('We will review this.'), findsOneWidget, reason: reason);
      }
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();
      expect(find.byType(CancelBookingSheet), findsOneWidget);
      await t.tap(btn('Keep my booking'));
      await t.pumpAndSettle();
      expect(find.byType(CancelBookingSheet), findsNothing);
      expect(work.count('withdraw'), 0);
    });

    for (final (name, reason, result, words) in [
      ('excused', 'Transport problem', const WithdrawResult(cancelKind: 'late', excused: true), 'This cancel did not affect your reliability.'),
      ('early', 'Transport problem', const WithdrawResult(cancelKind: 'early'), 'Your reliability drops a little.'),
      ('late', 'Transport problem', const WithdrawResult(cancelKind: 'late'), 'Attend jobs to build it back.'),
      ('emergency', 'Medical or family emergency', const WithdrawResult(cancelKind: 'late'), 'We will review this.'),
    ]) {
      testWidgets('after confirm ($name): the snackbar, Closed, contact gone', (t) async {
        final work = FakeWorkApi(apps: [confirmed()])..withdrawResult = result;
        await openSheet(t, work);
        await t.tap(find.text(reason));
        await t.pump();
        await t.tap(btn('Cancel booking'));
        await t.pumpAndSettle();
        expect(find.descendant(of: find.byType(SnackBar), matching: find.textContaining(words)), findsOneWidget);
        expect(find.text('You cancelled this booking.'), findsOneWidget);
        expect(find.byType(ContactButtons), findsNothing);
        expect(find.text('Address'), findsNothing);
      });
    }

    testWidgets('each of the five rows sends its own code with the cancel', (t) async {
      for (final (row, code) in [
        ('Medical or family emergency', WorkerCancelReason.emergency),
        ('I feel unsafe', WorkerCancelReason.unsafe),
        ('Transport problem', WorkerCancelReason.transport),
        ('Got another job', WorkerCancelReason.otherJob),
        ('Other', WorkerCancelReason.other),
      ]) {
        final work = FakeWorkApi(apps: [confirmed()]);
        await openSheet(t, work);
        await t.tap(find.text(row));
        await t.pump();
        await t.tap(btn('Cancel booking'));
        await t.pumpAndSettle();
        expect(work.withdrawReasons, [code], reason: row);
        expect(find.text('You cancelled this booking.'), findsOneWidget);
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('a failed cancel keeps the sheet and the chosen reason; the retry sends it again', (t) async {
      for (final error in [_net, const ApiError(ApiErrorCode.invalidReason), const ApiError(ApiErrorCode.server)]) {
        final work = FakeWorkApi(apps: [confirmed()])..withdrawError = error;
        await openSheet(t, work);
        await t.tap(find.text('I feel unsafe'));
        await t.pump();
        await t.tap(btn('Cancel booking'));
        await t.pumpAndSettle();
        expect(find.byType(CancelBookingSheet), findsOneWidget);
        expect(t.widget<ReasonList<WorkerCancelReason>>(find.byType(ReasonList<WorkerCancelReason>)).selected, WorkerCancelReason.unsafe);
        expect(find.byType(SnackBar), findsNothing, reason: 'nothing claims a review before the call succeeds');
        work.withdrawError = null;
        await t.tap(btn('Cancel booking'));
        await t.pumpAndSettle();
        expect(work.withdrawReasons, [WorkerCancelReason.unsafe, WorkerCancelReason.unsafe]);
        expect(find.descendant(of: find.byType(SnackBar), matching: find.textContaining('We will review this.')), findsOneWidget);
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('withdrawing a pending application and leaving standby send no reason', (t) async {
      for (final (bucket, open, confirm, line) in [
        (MyBucket.pending, 'Withdraw application', 'Withdraw', 'You withdrew.'),
        (MyBucket.standby, 'Leave standby', 'Leave standby', 'You left standby.'),
      ]) {
        final work = FakeWorkApi(apps: [testApp(bucket: bucket)]);
        await openBooking(t, work);
        await t.tap(btn(open));
        await t.pumpAndSettle();
        await t.tap(btn(confirm).last);
        await t.pumpAndSettle();
        expect(work.withdrawReasons, [null], reason: bucket.name);
        expect(find.text(line), findsWidgets);
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('after a cancel and a new application, a plain withdraw reads "You withdrew."', (t) async {
      final work = FakeWorkApi(apps: [confirmed()]);
      final c = await openBooking(t, work);
      await t.tap(btn('Cancel my booking'));
      await t.pumpAndSettle();
      await t.tap(find.text('Other'));
      await t.pump();
      await t.tap(btn('Cancel booking'));
      await t.pumpAndSettle();
      expect(find.text('You cancelled this booking.'), findsOneWidget);
      // A free cancel may apply again: the same application id is pending once more.
      work.apps = [testApp()];
      await c.read(myJobsProvider.notifier).refresh();
      await t.pumpAndSettle();
      await t.tap(btn('Withdraw application'));
      await t.pumpAndSettle();
      await t.tap(btn('Withdraw'));
      await t.pumpAndSettle();
      expect(find.text('You withdrew.'), findsOneWidget);
      expect(find.text('You cancelled this booking.'), findsNothing);
    });

    testWidgets('the reason is not in the saved list or in a crash report', (t) async {
      final cache = MemoryMyJobsCache();
      final reporter = RecordingReporter();
      final work = FakeWorkApi(apps: [confirmed()])..withdrawError = const ApiError(ApiErrorCode.server);
      final c = await pumpWork(t, work: work, cache: cache, reporter: reporter, path: Routes.bookingPath('app-1'));
      await t.tap(btn('Cancel my booking'));
      await t.pumpAndSettle();
      await t.tap(find.text('I feel unsafe'));
      await t.pump();
      await t.tap(btn('Cancel booking'));
      await t.pumpAndSettle();
      work.withdrawError = null;
      await t.tap(btn('Cancel booking'));
      await t.pumpAndSettle();
      expect(reporter.reports, isNotEmpty);
      expect(reporter.reports.join(), isNot(contains('unsafe')));
      expect(jsonEncode([for (final a in cache.saved!.items) a.toCacheJson()]), isNot(contains('unsafe')));
      expect(c.read(myJobsProvider).ownClose['app-1'], OwnClose.cancelled);
    });

    testWidgets('item 19: errors keep the sheet', (t) async {
      final work = FakeWorkApi(apps: [confirmed()])..withdrawError = _net;
      await openSheet(t, work);
      await t.tap(find.text('Other'));
      await t.pump();
      await t.tap(btn('Cancel booking'));
      await t.pumpAndSettle();
      expect(find.text('No internet. Your booking is not cancelled. Connect and try again.'), findsOneWidget);
      work.withdrawError = const ApiError(ApiErrorCode.invalidState);
      await t.tap(btn('Cancel booking'));
      await t.pumpAndSettle();
      expect(find.text('This booking is already closed.'), findsOneWidget);
      expect(find.byType(CancelBookingSheet), findsOneWidget);
    });
  });

  testWidgets('200 percent: booking, contact and the cancel sheet lay out', (t) async {
    await openBooking(t, FakeWorkApi(apps: [confirmed()]), textScale: 2.0, size: const Size(360, 2600));
    expect(t.takeException(), isNull);
    expect(find.byType(BookingScreen), findsOneWidget);
    await t.ensureVisible(btn('Cancel my booking'));
    await t.tap(btn('Cancel my booking'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(btn('Cancel booking'), findsOneWidget);
  });
}
