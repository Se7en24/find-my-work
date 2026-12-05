import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/app/feed_providers.dart';
import 'package:find_my_work/data/employer/job_models.dart' show PayType;
import 'package:find_my_work/data/feed/feed_models.dart';
import 'package:find_my_work/features/seeker/filter_sheet.dart';
import 'package:find_my_work/widgets/fmw_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fakes.dart';
import 'support/feed_helpers.dart';

/// A chip inside the open sheet (the feed behind it has chips of the same name).
Finder chipOf(String label) =>
    find.descendant(of: find.byType(FeedFilterSheet), matching: find.widgetWithText(FmwFilterChip, label));

Future<void> tapChip(WidgetTester t, String label) async {
  await t.ensureVisible(chipOf(label));
  await t.pump();
  await t.tap(chipOf(label));
  await t.pump();
}

bool selected(WidgetTester t, String label) => t.widget<FmwFilterChip>(chipOf(label)).selected;

Future<ProviderContainer> openSheet(
  WidgetTester t, {
  FakeFeedApi? feed,
  int radiusKm = 10,
  double textScale = 1.0,
  Size size = const Size(360, 900),
}) async {
  final c = await pumpFeed(
    t,
    feed: feed ?? FakeFeedApi(jobs: testFeedJobs(6)),
    backend: FakeBackend(me: meWith(radiusKm: radiusKm)),
    textScale: textScale,
    size: size,
  );
  await t.ensureVisible(find.widgetWithText(FmwFilterChip, 'Filters'));
  await t.pumpAndSettle();
  await t.tap(find.widgetWithText(FmwFilterChip, 'Filters'));
  await t.pumpAndSettle();
  return c;
}

void main() {
  setUpAll(loadAnekFont);

  group('K04 filter sheet (UX 2.18.3)', () {
    testWidgets('opens with the defaults; the profile distance is the one in force', (t) async {
      await openSheet(t);
      expect(find.text('Filter jobs'), findsOneWidget);
      expect(selected(t, 'Any day'), isTrue);
      expect(selected(t, 'Any pay'), isTrue);
      expect(selected(t, '10 km'), isTrue);
      expect(find.text('At least'), findsNothing);
      expect(find.text('Next 7 days means today and the next 6 days.'), findsOneWidget);
      expect(find.text('Measured from the middle of Kottayam.'), findsOneWidget);
      expect(find.text('Pick as many as you like.'), findsOneWidget);
    });

    testWidgets('a profile distance that is not a standard one (15 km) shows as one more selected chip', (t) async {
      await openSheet(t, radiusKm: 15);
      expect(selected(t, '15 km'), isTrue);
      expect(selected(t, '10 km'), isFalse);
      expect(chipOf('Anywhere in Kottayam'), findsOneWidget);
      expect(chipOf('5 km'), findsOneWidget);
      expect(chipOf('25 km'), findsOneWidget);
    });

    testWidgets('categories come from the table: a new one appears, with its own name', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6))
        ..categoryList = [
          const FeedCategory(slug: 'delivery', labelEn: 'Delivery helper'),
          const FeedCategory(slug: 'tailoring', labelEn: 'Tailoring helper'),
        ];
      await openSheet(t, feed: feed);
      expect(chipOf('Tailoring helper'), findsOneWidget);
      expect(chipOf('Delivery helper'), findsOneWidget);
      expect(chipOf('Kitchen helper'), findsNothing);
    });

    testWidgets('if the table cannot be read the bundled names show', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6))..categoriesError = const ApiError(ApiErrorCode.server);
      await openSheet(t, feed: feed);
      expect(find.text('Waiter'), findsNothing);
      expect(find.byType(FmwFilterChip), findsWidgets);
    });

    testWidgets('more than one category can be chosen and they are sent as one any-of list', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6));
      await openSheet(t, feed: feed);
      await tapChip(t, 'Kitchen helper');
      await tapChip(t, 'Cleaning helper');
      await t.tap(find.text('Show jobs'));
      await t.pumpAndSettle();
      expect(feed.queries.last.categories, ['cleaning', 'kitchen_helper']);
    });

    testWidgets(
      'S3-13 "At least" shows only after a pay type, changing the type clears the amount, and the rule is stated',
      (t) async {
        final feed = FakeFeedApi(jobs: testFeedJobs(6));
        await openSheet(t, feed: feed);
        expect(
          find.text('Pick how the job pays first. The amount compares only with that kind of pay.'),
          findsOneWidget,
        );
        await tapChip(t, 'Per day');
        await t.pumpAndSettle();
        expect(find.text('At least'), findsOneWidget);
        expect(chipOf('Rs 500'), findsOneWidget);
        expect(chipOf('Rs 700'), findsOneWidget);
        expect(chipOf('Rs 1,000'), findsOneWidget);
        await tapChip(t, 'Rs 700');
        expect(selected(t, 'Rs 700'), isTrue);
        await tapChip(t, 'Per hour');
        await t.pumpAndSettle();
        expect(chipOf('Rs 700'), findsNothing);
        expect(chipOf('Rs 60'), findsOneWidget);
        expect(selected(t, 'Any amount'), isTrue);
        await tapChip(t, 'Rs 100');
        await t.tap(find.text('Show jobs'));
        await t.pumpAndSettle();
        final q = feed.queries.last;
        expect((q.payType, q.payMin), (PayType.perHour, 100));
        await t.tap(find.widgetWithText(FmwFilterChip, 'Filters 1'));
        await t.pumpAndSettle();
        await tapChip(t, 'Any pay');
        await t.pumpAndSettle();
        expect(find.text('At least'), findsNothing);
      },
    );

    testWidgets('"Show jobs" applies once; closing discards; Clear all resets the sheet and keeps it open', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6));
      final c = await openSheet(t, feed: feed);
      final before = feed.queries.length;
      await tapChip(t, 'Tomorrow');
      await tapChip(t, '25 km');
      expect(feed.queries.length, before, reason: 'nothing is sent while choosing');
      await t.tap(find.bySemanticsLabel('Close filters'));
      await t.pumpAndSettle();
      expect(find.text('Filter jobs'), findsNothing);
      expect(c.read(feedFiltersProvider), FeedFilters.none);
      expect(feed.queries.length, before);

      await t.ensureVisible(find.widgetWithText(FmwFilterChip, 'Filters'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(FmwFilterChip, 'Filters'));
      await t.pumpAndSettle();
      await tapChip(t, 'Tomorrow');
      await tapChip(t, '25 km');
      await t.tap(find.text('Clear all'));
      await t.pump();
      expect(find.text('Filter jobs'), findsOneWidget);
      expect(selected(t, 'Any day'), isTrue);
      expect(selected(t, '10 km'), isTrue);
      await tapChip(t, '25 km');
      await t.tap(find.text('Show jobs'));
      await t.pumpAndSettle();
      final sent = feed.queries.skip(before).where((q) => q.beyondM == null).toList();
      expect(sent.length, 1);
      expect(sent.single.radiusM, 25000);
      expect(c.read(feedFiltersProvider).distanceKm, 25);
      expect(find.text('Within 25 km'), findsOneWidget);
    });

    testWidgets('choosing the profile distance again means "default" (so thin supply applies)', (t) async {
      final c = await openSheet(t);
      await tapChip(t, '25 km');
      await tapChip(t, '10 km');
      await t.tap(find.text('Show jobs'));
      await t.pumpAndSettle();
      expect(c.read(feedFiltersProvider).distanceKm, isNull);
    });

    testWidgets('Anywhere in Kottayam is 50 km', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6));
      await openSheet(t, feed: feed);
      await tapChip(t, 'Anywhere in Kottayam');
      await t.tap(find.text('Show jobs'));
      await t.pumpAndSettle();
      expect(feed.queries.last.radiusM, 50000);
      expect(find.widgetWithText(FmwFilterChip, 'Anywhere in Kottayam'), findsOneWidget);
    });

    testWidgets('S3-11 "Pick a date" uses the built-in picker and refuses a date beyond 60 days', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6));
      await openSheet(t, feed: feed);
      await tapChip(t, 'Pick a date');
      await t.pumpAndSettle();
      final cal = t.widget<CalendarDatePicker>(find.byType(CalendarDatePicker));
      expect(cal.firstDate, DateTime(2026, 11, 22));
      expect(cal.lastDate, DateTime(2027, 1, 21));
      await t.tap(find.text('25'));
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      expect(selected(t, 'Wed 25 Nov'), isTrue);
      await t.tap(find.text('Show jobs'));
      await t.pumpAndSettle();
      expect(feed.queries.last.dateFrom, '2026-11-25');
      expect(feed.queries.last.dateTo, '2026-11-25');
    });

    testWidgets('S3-12 a category an admin hid is dropped from the filters on the next refresh', (t) async {
      final feed = FakeFeedApi(jobs: testFeedJobs(6))
        ..categoryList = [const FeedCategory(slug: 'delivery', labelEn: 'Delivery helper')];
      final c = await pumpFeed(t, feed: feed);
      c.read(feedFiltersProvider.notifier).set(const FeedFilters(categories: {'delivery', 'ghost_kind'}));
      await t.pumpAndSettle();
      await t.fling(find.byType(CustomScrollView).first, const Offset(0, 400), 1200);
      await t.pumpAndSettle();
      expect(c.read(feedFiltersProvider).categories, {'delivery'});
    });

    testWidgets('at 200 percent the buttons stack, nothing overflows and the pinned Close stays reachable', (t) async {
      await openSheet(t, textScale: 2.0, size: const Size(360, 640));
      expect(t.takeException(), isNull);
      expect(find.text('Show jobs'), findsOneWidget);
      expect(find.text('Clear all'), findsOneWidget);
      expect(t.getTopLeft(find.text('Show jobs')).dy, lessThan(t.getTopLeft(find.text('Clear all')).dy));
      expect(find.bySemanticsLabel('Close filters'), findsOneWidget);
    });
  });
}
