import 'dart:async';

import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/app/session.dart';
import 'package:find_my_work/app/work_providers.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/work/local_stores.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/features/seeker/booking_card.dart';
import 'package:find_my_work/features/seeker/booking_screen.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:find_my_work/widgets/fmw_chip.dart';
import 'package:find_my_work/widgets/skeleton.dart';
import 'package:find_my_work/widgets/status_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';
import 'support/work_helpers.dart';

const _net = ApiError(ApiErrorCode.network);

Future<ProviderContainer> openJobs(
  WidgetTester t,
  FakeWorkApi work, {
  MemoryMyJobsCache? cache,
  TestClock? clock,
  double textScale = 1.0,
  Size size = const Size(360, 1800),
  bool settle = true,
}) async {
  final c = await pumpWork(t, work: work, cache: cache, clock: clock, textScale: textScale, size: size);
  c.read(routerProvider).go(Routes.myJobs);
  if (settle) {
    await t.pumpAndSettle();
  } else {
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
  }
  return c;
}

Future<void> chip(WidgetTester t, String label) async {
  final f = find.widgetWithText(FmwFilterChip, label);
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAnekFont);

  group('K08 chips and order (item 7)', () {
    testWidgets('counts in words, opens on the first chip with cards, one at a time', (t) async {
      final work = FakeWorkApi(
        apps: [
          testApp(id: 'p1', title: 'Pending one'),
          testApp(id: 'p2', title: 'Pending two'),
          testApp(id: 's1', title: 'Standby one', bucket: MyBucket.standby),
        ],
      );
      await openJobs(t, work);
      expect(find.widgetWithText(FmwFilterChip, 'Confirmed'), findsOneWidget);
      expect(find.widgetWithText(FmwFilterChip, 'Pending 2'), findsOneWidget);
      expect(find.widgetWithText(FmwFilterChip, 'Standby 1'), findsOneWidget);
      expect(find.widgetWithText(FmwFilterChip, 'Closed'), findsOneWidget);
      expect(find.text('Pending one'), findsOneWidget, reason: 'Confirmed is empty, so Pending opens');
      expect(find.text('Standby one'), findsNothing);
      // The server order, as given.
      expect(t.getTopLeft(find.text('Pending one')).dy, lessThan(t.getTopLeft(find.text('Pending two')).dy));
      await chip(t, 'Standby 1');
      expect(find.text('Standby one'), findsOneWidget);
      expect(find.text('Pending one'), findsNothing);
      await chip(t, 'Confirmed');
      expect(find.text('Nothing in Confirmed right now.'), findsOneWidget);
    });

    testWidgets('Closed is paged 20 at a time', (t) async {
      final work = FakeWorkApi(
        apps: [for (var i = 1; i <= 25; i++) testApp(id: 'c$i', title: 'Closed $i', bucket: MyBucket.closed)],
      );
      final c = await openJobs(t, work, size: const Size(360, 9000));
      expect(c.read(myJobsProvider).inBucket(MyBucket.closed).length, 20);
      await t.tap(find.text('Show more'));
      await t.pumpAndSettle();
      expect(c.read(myJobsProvider).inBucket(MyBucket.closed).length, 25);
      expect(find.text('Show more'), findsNothing);
    });
  });

  group('K08 cards (item 8)', () {
    Future<void> card(WidgetTester t, MyApplication a, {String? line, String? button, String? noButton}) async {
      await openJobs(t, FakeWorkApi(apps: [a]));
      if (line != null) expect(find.text(line), findsOneWidget, reason: line);
      if (button != null) expect(find.widgetWithText(FmwButton, button), findsOneWidget, reason: button);
      if (noButton != null) expect(find.widgetWithText(FmwButton, noButton), findsNothing, reason: noButton);
      await t.pumpWidget(const SizedBox());
    }

    testWidgets('every row of the stub table', (t) async {
      await card(t, testApp(), line: 'Applied 2 hours ago.', button: 'Withdraw');
      await card(t, testApp(jobStatus: 'filled'), line: 'All places are taken now. You may be added as a backup.');
      await card(
        t,
        testApp(bucket: MyBucket.confirmed, canConfirm: true),
        line: 'Tap to tell the employer you are coming.',
        button: "Yes, I'm coming",
        noButton: 'Withdraw',
      );
      await card(
        t,
        testApp(bucket: MyBucket.confirmed, confirmedAt: feedNow),
        line: 'You told the employer you are coming.',
        noButton: "Yes, I'm coming",
      );
      await card(t, testApp(bucket: MyBucket.confirmed, canConfirm: true, movedUp: true), line: 'A place opened and you moved up.');
      await card(t, testApp(bucket: MyBucket.standby), line: 'You are first in line.', button: 'Leave standby');
      await card(t, testApp(bucket: MyBucket.standby, standby: 3), line: 'You are number 3 in line. If a place opens, you move up.');
      for (final (status, jobStatus, line) in [
        (AppStatus.rejected, 'open', 'Not selected.'),
        (AppStatus.withdrawn, 'open', 'You withdrew.'),
        (AppStatus.released, 'open', 'The employer removed you from this job. This does not affect your reliability.'),
        (AppStatus.jobCancelled, 'cancelled', 'This job was cancelled.'),
        (AppStatus.pending, 'open', 'Job ended.'),
      ]) {
        await card(t, testApp(bucket: MyBucket.closed, status: status, jobStatus: jobStatus), line: line);
      }
    });

    testWidgets('a card is one stop with its button as its own action; nothing private is in the tree', (t) async {
      final work = FakeWorkApi(apps: [testApp(bucket: MyBucket.confirmed, canConfirm: true, contactAllowed: true)]);
      await openJobs(t, work);
      final h = t.ensureSemantics();
      final label = t.getSemantics(find.bySemanticsLabel(RegExp('^Tea stall helper'))).label;
      expect(label, contains('600 rupees per day'));
      expect(label, contains('Confirmed'));
      expect(label, contains('Tap to tell the employer you are coming.'));
      expect(find.bySemanticsLabel("Yes, I'm coming"), findsOneWidget);
      h.dispose();
      await expectNothingPrivate(t, also: ['Main Road']);
      expect(work.count('contact'), 0, reason: 'no number is asked for from a list');
      expect(work.count('jobPlace'), 0);
    });

    testWidgets('leaving standby records "You left standby."', (t) async {
      final work = FakeWorkApi(apps: [testApp(bucket: MyBucket.standby)]);
      await openJobs(t, work);
      await t.tap(find.widgetWithText(FmwButton, 'Leave standby'));
      await t.pumpAndSettle();
      expect(find.text('Leave standby?'), findsOneWidget);
      expect(find.text('You will leave the waiting list. This does not affect your reliability.'), findsOneWidget);
      await t.tap(find.widgetWithText(FmwButton, 'Leave standby').last);
      await t.pumpAndSettle();
      expect(work.count('withdraw'), 1);
      await chip(t, 'Closed');
      expect(find.text('You left standby.'), findsWidgets); // the card line and the snackbar
    });
  });

  group('K08 states (item 9)', () {
    testWidgets('loading skeletons, then slow with Retry', (t) async {
      final work = FakeWorkApi(apps: [testApp()])..holdList = Completer();
      await openJobs(t, work, settle: false);
      expect(find.byType(SkeletonJobCard), findsNWidgets(3));
      await t.pump(const Duration(seconds: 9));
      expect(find.text('Taking longer than usual.'), findsOneWidget);
      work.holdList!.complete();
      await t.pumpAndSettle();
      expect(find.text('Tea stall helper'), findsOneWidget);
    });

    testWidgets('empty: "No jobs yet" and "Find jobs" goes to the Jobs tab', (t) async {
      await openJobs(t, FakeWorkApi());
      expect(find.text('No jobs yet'), findsOneWidget);
      expect(find.text('Jobs you apply for show here.'), findsOneWidget);
      await t.tap(find.text('Find jobs'));
      await t.pumpAndSettle();
      expect(find.text('Work near you. Today.'), findsOneWidget);
    });

    testWidgets('error without a saved list, then Retry', (t) async {
      final work = FakeWorkApi(apps: [testApp()])..listError = const ApiError(ApiErrorCode.server);
      await openJobs(t, work);
      expect(find.text('We could not load your jobs'), findsOneWidget);
      work.listError = null;
      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();
      expect(find.text('Tea stall helper'), findsOneWidget);
    });

    testWidgets('offline without a saved list', (t) async {
      await openJobs(t, FakeWorkApi()..listError = _net);
      expect(find.text('No internet'), findsOneWidget);
      expect(find.text('Connect to see your jobs.'), findsOneWidget);
    });

    testWidgets('offline with the saved list, and a write says "No internet"', (t) async {
      final cache = MemoryMyJobsCache()
        ..user = 'u1'
        ..saved = SavedJobs(
          savedAt: feedAt(-1),
          items: [testApp(bucket: MyBucket.confirmed, canConfirm: true)],
          counts: {MyBucket.confirmed: 1},
        );
      final work = FakeWorkApi()
        ..listError = _net
        ..confirmError = _net;
      await openJobs(t, work, cache: cache);
      expect(find.text('Saved list from 1 hour ago. You are offline.'), findsOneWidget);
      await t.tap(find.widgetWithText(FmwButton, "Yes, I'm coming"));
      await t.pumpAndSettle();
      expect(find.text('No internet. Not sent. Connect and try again.'), findsOneWidget);
    });

    testWidgets('error with the saved list keeps it under a banner', (t) async {
      final work = FakeWorkApi(apps: [testApp()]);
      final c = await openJobs(t, work);
      work.listError = const ApiError(ApiErrorCode.server);
      await c.read(myJobsProvider.notifier).refresh();
      await t.pumpAndSettle();
      expect(find.text('We could not refresh. Your list is still here.'), findsOneWidget);
      expect(find.text('Tea stall helper'), findsOneWidget);
    });

    testWidgets('a status change on refresh: the "Updated" word, one announcement, and the pill change', (t) async {
      final work = FakeWorkApi(apps: [testApp(bucket: MyBucket.standby)]);
      final c = await openJobs(t, work);
      work.apps = [testApp(bucket: MyBucket.confirmed, canConfirm: true, movedUp: true)];
      await c.read(myJobsProvider.notifier).refresh();
      await t.pumpAndSettle();
      // The chip follows the rule again: Confirmed now has the card.
      expect(find.text('Updated'), findsOneWidget);
      expect(find.text('A place opened and you moved up.'), findsOneWidget);
      expect(find.bySemanticsLabel('My jobs updated. Tea stall helper is now confirmed.'), findsOneWidget);
      await t.tap(find.text('Tea stall helper'));
      await t.pumpAndSettle();
      expect(find.byType(BookingScreen), findsOneWidget);
      expect(c.read(myJobsProvider).updated, isEmpty);
    });

    testWidgets('W07 morph stands still under reduce motion', (t) async {
      for (final reduce in [false, true]) {
        await t.pumpWidget(
          MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: harness(BookingCard(app: testApp(bucket: MyBucket.confirmed), now: feedNow, onOpen: () {})),
          ),
        );
        final d = t.widget<AnimatedSwitcher>(find.byType(AnimatedSwitcher)).duration;
        expect(find.byType(StatusPill), findsOneWidget);
        // The harness puts its own MediaQuery above; check the card under the flag directly.
        await t.pumpWidget(
          harness(
            Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
                child: BookingCard(app: testApp(bucket: MyBucket.confirmed), now: feedNow, onOpen: () {}),
              ),
            ),
          ),
        );
        final duration = t.widget<AnimatedSwitcher>(find.byType(AnimatedSwitcher)).duration;
        expect(duration == Duration.zero, reduce, reason: 'reduce=$reduce first=$d');
      }
    });
  });

  group('the saved list (items 10 and 11)', () {
    testWidgets('a good load is saved; log out clears it', (t) async {
      final cache = MemoryMyJobsCache();
      final c = await openJobs(t, FakeWorkApi(apps: [testApp()]), cache: cache);
      expect(cache.user, 'u1');
      expect(cache.saved!.items.single.title, 'Tea stall helper');
      await c.read(sessionProvider.notifier).logout();
      await t.pumpAndSettle();
      expect(cache.clears, greaterThan(0));
      expect(cache.saved, isNull);
    });

    testWidgets('older than 24 hours is not shown', (t) async {
      final cache = MemoryMyJobsCache()
        ..user = 'u1'
        ..saved = SavedJobs(savedAt: feedAt(-25), items: [testApp()], counts: {MyBucket.pending: 1});
      await openJobs(t, FakeWorkApi()..listError = _net, cache: cache);
      expect(find.text('Tea stall helper'), findsNothing);
      expect(find.text('No internet'), findsOneWidget);
    });

    testWidgets('another account sees none of the previous list', (t) async {
      final cache = MemoryMyJobsCache()
        ..user = 'someone-else'
        ..saved = SavedJobs(savedAt: feedAt(-1), items: [testApp()], counts: {MyBucket.pending: 1});
      await openJobs(t, FakeWorkApi()..listError = _net, cache: cache);
      expect(find.text('Tea stall helper'), findsNothing);
    });
  });

  testWidgets('200 percent and 360 dp: the cards lay out and the Yes button stays one full width button', (t) async {
    final work = FakeWorkApi(
      apps: [
        testApp(
          bucket: MyBucket.confirmed,
          canConfirm: true,
          movedUp: true,
          title: 'Wedding waiter and serving staff for a big family function',
          employer: 'Home in Changanassery town centre',
        ),
      ],
    );
    await openJobs(t, work, textScale: 2.0, size: const Size(360, 1800));
    expect(t.takeException(), isNull);
    final size = t.getSize(find.widgetWithText(FmwButton, "Yes, I'm coming"));
    expect(size.height, greaterThanOrEqualTo(56));
    expect(size.width, greaterThan(280));
  });
}
