import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/features/ratings/done_cards.dart';
import 'package:find_my_work/features/ratings/rating_sheet.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:find_my_work/widgets/fmw_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';
import 'support/work_helpers.dart';

/// Slice 6 round 1, worker side (D32): the paid note, rating the employer, disputing a No-show.

Finder btn(String label) => find.widgetWithText(FmwButton, label);
Finder sheetBtn(String label) => find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(FmwButton, label));

MyApplication came({
  PaidState? paid = PaidState.none,
  bool canRate = true,
  bool rated = false,
  bool contact = true,
}) => testApp(
  bucket: MyBucket.done,
  outcome: AttendanceOutcome.attended,
  startHours: -30,
  paidState: paid,
  canRate: canRate,
  rated: rated,
  rateUntil: feedAt(100),
  contactAllowed: contact,
  contactExpiresAt: feedAt(10),
);

MyApplication noShow({bool canDispute = true, DisputeState? state}) => testApp(
  bucket: MyBucket.done,
  outcome: AttendanceOutcome.noShow,
  startHours: -30,
  canDispute: canDispute,
  disputeState: state,
);

Future<ProviderContainer> open(WidgetTester t, FakeWorkApi work, {double textScale = 1.0, Size size = const Size(360, 2400)}) async {
  final c = await pumpWork(t, work: work, textScale: textScale, size: size);
  c.read(routerProvider).push(Routes.bookingPath('app-1'));
  await t.pumpAndSettle();
  return c;
}

void main() {
  setUpAll(loadAnekFont);

  group('K14 "Did {place} pay you?"', () {
    testWidgets('the question, the honesty line above the buttons, two buttons and nothing about Verified or Report', (t) async {
      await open(t, FakeWorkApi(apps: [came()]));
      expect(find.text('Did Hotel Anand pay you?'), findsOneWidget);
      expect(find.text('We keep a note of your answer. We do not check payments.'), findsOneWidget);
      expect(btn('Yes, I was paid'), findsOneWidget);
      expect(btn('Not yet'), findsOneWidget);
      expect(t.getTopLeft(find.text('We keep a note of your answer. We do not check payments.')).dy, lessThan(t.getTopLeft(btn('Yes, I was paid')).dy));
      expect(find.textContaining('Ask me later'), findsNothing);
      expect(find.textContaining('Report'), findsNothing);
      await expectNothingPrivate(t);
    });

    testWidgets('Yes is recorded at once, the card turns into a quiet line and nothing can undo it', (t) async {
      final work = FakeWorkApi(apps: [came()]);
      await open(t, work);
      await t.tap(btn('Yes, I was paid'));
      await t.pumpAndSettle();
      expect(work.calls, contains('paid:yes'));
      expect(find.text('You said you were paid. Thank you.'), findsOneWidget);
      expect(btn('Yes, I was paid'), findsNothing);
      expect(btn('Not yet'), findsNothing);
      expect(find.textContaining('Change answer'), findsNothing);
    });

    testWidgets('Not yet opens the sheet with Call and WhatsApp while the window is open', (t) async {
      final work = FakeWorkApi(apps: [came()]);
      await open(t, work);
      await t.tap(btn('Not yet'));
      await t.pumpAndSettle();
      expect(work.calls, contains('paid:notyet'));
      expect(find.text('Not paid yet?'), findsOneWidget);
      expect(find.textContaining('Ask Hotel Anand for your pay. You can call them until'), findsOneWidget);
      expect(find.textContaining('Call Hotel Anand'), findsWidgets);
      expect(find.text('We keep a note of your answer. We do not check payments.'), findsWidgets);
      await t.tap(sheetBtn('Close'));
      await t.pumpAndSettle();
      expect(find.text('You said not yet.'), findsOneWidget);
      expect(btn('I was paid now'), findsOneWidget);
    });

    testWidgets('Not yet after the call window: the "way to report is coming" line, no Report button, no number', (t) async {
      await open(t, FakeWorkApi(apps: [came(contact: false)]));
      await t.tap(btn('Not yet'));
      await t.pumpAndSettle();
      expect(find.text('The call window has closed. A way to report this is coming.'), findsOneWidget);
      expect(btn('Report this'), findsNothing);
      expect(find.textContaining('Call '), findsNothing);
    });

    testWidgets('Not yet can become Yes', (t) async {
      final work = FakeWorkApi(apps: [came(paid: PaidState.notYet)]);
      await open(t, work);
      expect(find.text('You said not yet.'), findsOneWidget);
      await t.tap(btn('I was paid now'));
      await t.pumpAndSettle();
      expect(work.calls, contains('paid:yes'));
      expect(find.text('You said you were paid. Thank you.'), findsOneWidget);
    });

    testWidgets('offline keeps the buttons and says so; a server error says so plainly', (t) async {
      final work = FakeWorkApi(apps: [came()])..paidAnswerError = const ApiError(ApiErrorCode.network);
      await open(t, work);
      await t.tap(btn('Yes, I was paid'));
      await t.pumpAndSettle();
      expect(find.text('No internet. Connect to send.'), findsOneWidget);
      expect(btn('Yes, I was paid'), findsOneWidget);
      work.paidAnswerError = const ApiError(ApiErrorCode.server);
      await t.tap(btn('Yes, I was paid'));
      await t.pumpAndSettle();
      expect(find.text('We could not send your answer. Try again.'), findsOneWidget);
    });

    testWidgets('no card for a slot the server gave no paid state (No-show, auto-completed)', (t) async {
      await open(t, FakeWorkApi(apps: [testApp(bucket: MyBucket.done, outcome: AttendanceOutcome.notMarked, startHours: -30)]));
      expect(find.byType(PaidCard), findsNothing);
      expect(find.byType(RateCard), findsNothing);
    });

    testWidgets('at 200 percent the buttons stack at full width', (t) async {
      await open(t, FakeWorkApi(apps: [came()]), textScale: 2.0, size: const Size(360, 900));
      expect(t.takeException(), isNull);
      expect(t.getSize(btn('Yes, I was paid')).width, greaterThan(250));
      expect(t.getSize(btn('Yes, I was paid')).height, greaterThanOrEqualTo(48));
    });

    testWidgets('a screen reader gets the card as one group with the question first', (t) async {
      await open(t, FakeWorkApi(apps: [came()]));
      final h = t.ensureSemantics();
      expect(find.bySemanticsLabel(RegExp('Did Hotel Anand pay you')), findsWidgets);
      h.dispose();
    });
  });

  group('K10 rating the employer', () {
    Future<void> openSheet(WidgetTester t, FakeWorkApi work, {Size size = const Size(360, 2400), double scale = 1.0}) async {
      await open(t, work, size: size, textScale: scale);
      await t.scrollUntilVisible(btn('Rate'), 200);
      await t.pumpAndSettle();
      await t.tap(btn('Rate'));
      await t.pumpAndSettle();
    }

    testWidgets('the card says when rating closes; the sheet starts empty with Send off', (t) async {
      final work = FakeWorkApi(apps: [came()]);
      await open(t, work);
      expect(find.text('Rate Hotel Anand'), findsOneWidget);
      expect(find.textContaining('Rating closes'), findsOneWidget);
      await t.tap(btn('Rate'));
      await t.pumpAndSettle();
      expect(find.byType(RatingSheet), findsOneWidget);
      expect(t.widget<FmwButton>(sheetBtn('Send rating')).onPressed, isNull);
      expect(find.text('Choose a rating first'), findsWidgets);
      expect(find.textContaining('Your rating is private until Hotel Anand has rated you, or until'), findsOneWidget);
      expect(find.text('You cannot change it after you send it.'), findsOneWidget);
      expect(find.text('Tag (optional, pick one)'), findsNothing, reason: 'tags only at 4 and 5 stars');
    });

    testWidgets('4 stars offer four tags, one at a time; 3 stars take the tag away', (t) async {
      await openSheet(t, FakeWorkApi(apps: [came()]));
      await t.tap(find.byKey(const ValueKey('star4')));
      await t.pumpAndSettle();
      expect(find.text('4 of 5, Good'), findsOneWidget);
      for (final w in ['On-time pay', 'Respectful', 'Clear instructions', 'Safe place']) {
        expect(find.widgetWithText(FmwFilterChip, w), findsOneWidget, reason: w);
      }
      await t.tap(find.widgetWithText(FmwFilterChip, 'Respectful'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FmwFilterChip, 'Safe place'));
      await t.pumpAndSettle();
      expect(t.widget<FmwFilterChip>(find.widgetWithText(FmwFilterChip, 'Respectful')).selected, isFalse);
      expect(t.widget<FmwFilterChip>(find.widgetWithText(FmwFilterChip, 'Safe place')).selected, isTrue);
      await t.tap(find.byKey(const ValueKey('star3')));
      await t.pumpAndSettle();
      expect(find.widgetWithText(FmwFilterChip, 'Safe place'), findsNothing);
    });

    testWidgets('Send passes the stars and the one tag, closes, says it stays private, and the card turns into the answered line', (t) async {
      final work = FakeWorkApi(apps: [came()]);
      await openSheet(t, work);
      await t.tap(find.byKey(const ValueKey('star5')));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FmwFilterChip, 'On-time pay'));
      await t.pumpAndSettle();
      await t.tap(sheetBtn('Send rating'));
      await t.pumpAndSettle();
      expect(work.submitted.single, (app: 'app-1', stars: 5, tag: 'paid_on_time'));
      expect(find.byType(RatingSheet), findsNothing);
      expect(find.textContaining('Rating sent. It stays private until'), findsOneWidget);
      expect(find.textContaining('You rated Hotel Anand. It stays private until they rate you'), findsOneWidget);
      expect(btn('Rate'), findsNothing, reason: 'no edit');
    });

    testWidgets('a low rating sends no tag and no Report offer', (t) async {
      final work = FakeWorkApi(apps: [came()]);
      await openSheet(t, work);
      await t.tap(find.byKey(const ValueKey('star2')));
      await t.pumpAndSettle();
      expect(find.textContaining('Report'), findsNothing);
      await t.tap(sheetBtn('Send rating'));
      await t.pumpAndSettle();
      expect(work.submitted.single, (app: 'app-1', stars: 2, tag: null));
    });

    testWidgets('Not now stores nothing and the slot stays open', (t) async {
      final work = FakeWorkApi(apps: [came()]);
      await openSheet(t, work);
      await t.tap(find.byKey(const ValueKey('star4')));
      await t.pumpAndSettle();
      await t.tap(sheetBtn('Not now'));
      await t.pumpAndSettle();
      expect(work.submitted, isEmpty);
      expect(btn('Rate'), findsOneWidget);
    });

    for (final (name, error, line) in [
      ('window closed', const ApiError(ApiErrorCode.ratingWindowClosed), 'The time to rate has passed.'),
      ('already rated', const ApiError(ApiErrorCode.alreadyRated), 'You already rated this job.'),
      ('not rateable', const ApiError(ApiErrorCode.notRateable), 'This job cannot be rated.'),
      ('offline', const ApiError(ApiErrorCode.network), 'No internet. Connect to send.'),
      ('server', const ApiError(ApiErrorCode.server), 'We could not send your rating. Try again.'),
    ]) {
      testWidgets('$name: fixed copy, the star choice stays', (t) async {
        final work = FakeWorkApi(apps: [came()])..ratingError = error;
        await openSheet(t, work);
        await t.tap(find.byKey(const ValueKey('star4')));
        await t.pumpAndSettle();
        await t.tap(sheetBtn('Send rating'));
        await t.pumpAndSettle();
        expect(find.text(line), findsOneWidget);
        expect(find.text('4 of 5, Good'), findsOneWidget);
      });
    }

    testWidgets('the stars are one slider for a screen reader, with increase and decrease', (t) async {
      await openSheet(t, FakeWorkApi(apps: [came()]));
      await t.tap(find.byKey(const ValueKey('star3')));
      await t.pumpAndSettle();
      final h = t.ensureSemantics();
      final node = t.getSemantics(find.bySemanticsLabel('Rating').first);
      expect(node.value, '3 of 5, Okay');
      expect(node.increasedValue, '4 of 5, Good');
      expect(node.decreasedValue, '2 of 5, Fair');
      h.dispose();
    });

    testWidgets('at 200 percent the sheet scrolls, the stars stay one row of 48 dp targets and the buttons stack', (t) async {
      await openSheet(t, FakeWorkApi(apps: [came()]), size: const Size(360, 800), scale: 2.0);
      await t.tap(find.byKey(const ValueKey('star4')));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(t.getSize(find.byKey(const ValueKey('star1'))).height, greaterThanOrEqualTo(48));
      expect(t.getTopLeft(find.byKey(const ValueKey('star1'))).dy, t.getTopLeft(find.byKey(const ValueKey('star5'))).dy);
      expect(t.getSize(sheetBtn('Send rating')).width, greaterThan(250));
    });

    testWidgets('rating is open whatever the paid answer is (D17: independent)', (t) async {
      await open(t, FakeWorkApi(apps: [came(paid: PaidState.notYet)]));
      expect(btn('Rate'), findsOneWidget);
    });

    testWidgets('after rating the server sends no close time: the card never prints an empty date', (t) async {
      await open(t, FakeWorkApi(apps: [testApp(bucket: MyBucket.done, outcome: AttendanceOutcome.attended, startHours: -30, paidState: PaidState.yes, rated: true)]));
      expect(find.text('You rated Hotel Anand.'), findsOneWidget);
      expect(find.textContaining('or .'), findsNothing);
    });

    testWidgets('a closed window reads "Rating closed." with no button', (t) async {
      await open(t, FakeWorkApi(apps: [came(canRate: false)]));
      expect(find.text('Rating closed.'), findsOneWidget);
      expect(btn('Rate'), findsNothing);
    });
  });

  group('disputing a No-show', () {
    testWidgets('the button opens the sheet: fixed reasons, once, the penalty words; no free text field', (t) async {
      await open(t, FakeWorkApi(apps: [noShow()]));
      await t.tap(btn('I was there. Dispute this.'));
      await t.pumpAndSettle();
      expect(find.text('Dispute this mark'), findsOneWidget);
      expect(find.textContaining('Until then it does not affect your reliability.'), findsOneWidget);
      for (final w in ['I was there on time', 'The employer sent me away', 'Wrong person marked', 'Something else']) {
        expect(find.text(w), findsOneWidget, reason: w);
      }
      expect(find.text('You can only dispute once.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('Send sends the chosen code; then the card shows Under review and the frozen line, and no second button', (t) async {
      final work = FakeWorkApi(apps: [noShow()]);
      await open(t, work);
      await t.tap(btn('I was there. Dispute this.'));
      await t.pumpAndSettle();
      await t.tap(find.text('The employer sent me away'));
      await t.pumpAndSettle();
      await t.tap(sheetBtn('Send dispute'));
      await t.pumpAndSettle();
      expect(work.disputes.single, (app: 'app-1', reason: DisputeReason.sentAway));
      expect(find.text('Under review'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget, reason: 'the job stays in Done');
      expect(find.text('We are looking at this. This mark does not affect your reliability while we look.'), findsOneWidget);
      expect(btn('I was there. Dispute this.'), findsNothing);
    });

    testWidgets('a reason is optional', (t) async {
      final work = FakeWorkApi(apps: [noShow()]);
      await open(t, work);
      await t.tap(btn('I was there. Dispute this.'));
      await t.pumpAndSettle();
      await t.tap(sheetBtn('Send dispute'));
      await t.pumpAndSettle();
      expect(work.disputes.single.reason, isNull);
    });

    for (final (name, error, line) in [
      ('two already open', const ApiError(ApiErrorCode.tooManyDisputes), 'You already have 2 disputes waiting for a decision.'),
      ('time passed', const ApiError(ApiErrorCode.notFound), 'The time to dispute has passed.'),
      ('offline', const ApiError(ApiErrorCode.network), 'No internet. Connect to send.'),
      ('server', const ApiError(ApiErrorCode.server), 'We could not send this. Try again.'),
    ]) {
      testWidgets('$name: fixed copy', (t) async {
        final work = FakeWorkApi(apps: [noShow()])..disputeError = error;
        await open(t, work);
        await t.tap(btn('I was there. Dispute this.'));
        await t.pumpAndSettle();
        await t.tap(sheetBtn('Send dispute'));
        await t.pumpAndSettle();
        expect(find.text(line), findsOneWidget);
      });
    }

    testWidgets('rejected: the mark stands; no button; not allowed again', (t) async {
      await open(t, FakeWorkApi(apps: [noShow(canDispute: false, state: DisputeState.rejected)]));
      expect(find.text('We reviewed this. The mark stands.'), findsOneWidget);
      expect(btn('I was there. Dispute this.'), findsNothing);
    });

    testWidgets('no button when the server says it cannot be disputed (after 7 days, or once)', (t) async {
      await open(t, FakeWorkApi(apps: [noShow(canDispute: false)]));
      expect(btn('I was there. Dispute this.'), findsNothing);
    });

    testWidgets('a No-show has no paid card and no rating card', (t) async {
      await open(t, FakeWorkApi(apps: [noShow()]));
      expect(find.byType(PaidCard), findsNothing);
      expect(find.byType(RateCard), findsNothing);
    });
  });

  group('K08 Done card', () {
    Future<void> myJobs(WidgetTester t, List<MyApplication> apps, {double scale = 1.0}) async {
      final c = await pumpWork(t, work: FakeWorkApi(apps: apps), textScale: scale, size: const Size(360, 1800));
      c.read(routerProvider).go(Routes.myJobs);
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FmwFilterChip, 'Done 1'));
      await t.pumpAndSettle();
    }

    testWidgets('small answer lines: were you paid, not rated yet', (t) async {
      await myJobs(t, [came()]);
      expect(find.text('Answer: were you paid?'), findsOneWidget);
      expect(find.text('Not rated yet.'), findsOneWidget);
    });

    testWidgets('after answers: what you said and that you rated', (t) async {
      await myJobs(t, [came(paid: PaidState.yes, canRate: false, rated: true)]);
      expect(find.text('You said you were paid.'), findsOneWidget);
      expect(find.text('You rated this job.'), findsOneWidget);
    });

    testWidgets('a disputed No-show shows the Under review pill beside Done', (t) async {
      await myJobs(t, [noShow(canDispute: false, state: DisputeState.open)]);
      expect(find.text('Under review'), findsOneWidget);
      expect(find.text('Done'), findsWidgets);
    });

    testWidgets('no score, count or Verified anywhere on the Done card', (t) async {
      await myJobs(t, [came()]);
      await expectNothingPrivate(t);
    });
  });
}
