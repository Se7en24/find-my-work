import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/app/providers.dart' show modeProvider;
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/employer/job_models.dart' show PostStatus;
import 'package:find_my_work/data/identity/models.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:find_my_work/widgets/fmw_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';
import 'support/work_helpers.dart';

/// Slice 5a round 1, cross-cutting (UX 2.20.14 items 36 to 39): the 60 second
/// refresh, the space switch, the tree search and the large text sizes.

Finder btn(String label) => find.widgetWithText(FmwButton, label);

FakeBackend hiring() => FakeBackend(
  me: testMe(
    mode: AppMode.employer,
    employer: const EmployerSummary(
      businessName: 'Hotel Anand',
      type: EmployerType.restaurant,
      areaId: 1,
      displayLabel: 'Hotel Anand',
      tier: 'established',
    ),
  ),
);

MyCompensation owing(List<EmployerOwedItem> items) => MyCompensation(
  employer: EmployerOwed(
    owedTotalInr: items.where((i) => i.state.isOpen).fold(0, (a, i) => a + (i.amountInr ?? 0)),
    owedCount: items.length,
    postingBlocked: true,
    items: items,
  ),
);

JobCancelPreview tier2() => const JobCancelPreview(
  tier: 2,
  confirmedCount: 3,
  backupCount: 1,
  perWorkerInr: 200,
  totalInr: 600,
  capInr: 300,
  workers: [OwedLine(name: 'Arun K.', amountInr: 200), OwedLine(name: 'Anu M.', amountInr: 200), OwedLine(name: 'Ravi S.', amountInr: 200)],
);

void main() {
  setUpAll(loadAnekFont);

  group('refresh every minute while in view (item 36)', () {
    testWidgets('E15 asks again after 60 seconds and shows what changed', (t) async {
      final work = FakeWorkApi()..compensation = owing([testOwed()]);
      await pumpWork(t, work: work, mode: AppMode.employer, backend: hiring(), path: Routes.owed);
      expect(find.text('You owe Rs 200 in total.'), findsOneWidget);
      final before = work.count('myCompensation');
      work.compensation = owing([testOwed(state: CompState.received)]);
      await t.pump(const Duration(seconds: 61));
      await t.pumpAndSettle();
      expect(work.count('myCompensation'), greaterThan(before));
      expect(find.text('You owe Rs 200 in total.'), findsNothing);
    });

    testWidgets('K08 refreshes the owed strip too, and a settled record drops out', (t) async {
      final work = FakeWorkApi(apps: [testApp(id: 'c', bucket: MyBucket.confirmed)])
        ..compensation = MyCompensation(worker: WorkerOwed(items: [testWorkerOwed()]));
      final c = await pumpWork(t, work: work, size: const Size(360, 1800));
      c.read(routerProvider).go(Routes.myJobs);
      await t.pumpAndSettle();
      expect(find.text('Owed to you'), findsOneWidget);
      work.compensation = const MyCompensation(worker: WorkerOwed());
      await t.pump(const Duration(seconds: 61));
      await t.pumpAndSettle();
      expect(find.text('Owed to you'), findsNothing);
    });
  });

  group('space switch (item 37)', () {
    testWidgets('an open cancel sheet closes when the space is switched, and nothing is sent', (t) async {
      final work = FakeWorkApi()..jobCancelPreviewValue = tier2();
      final c = await pumpWork(
        t,
        work: work,
        mode: AppMode.employer,
        posts: FakeEmployerJobs(posts: [testPost(start: feedAt(5), confirmed: 3)]),
        path: Routes.postDetailPath('p1'),
      );
      await t.ensureVisible(find.bySemanticsLabel('Cancel job, opens the cost').first);
      await t.tap(find.bySemanticsLabel('Cancel job, opens the cost').first);
      await t.pumpAndSettle();
      expect(find.byType(FmwSheetBody), findsOneWidget);
      c.read(modeProvider.notifier).set(AppMode.seeker);
      await t.pumpAndSettle();
      expect(find.byType(FmwSheetBody), findsNothing);
      expect(work.count('cancelJob'), 0);
    });

    testWidgets('an open "I received it" sheet closes on a switch', (t) async {
      final work = FakeWorkApi(apps: [testApp(id: 'c', bucket: MyBucket.confirmed)])
        ..compensation = MyCompensation(worker: WorkerOwed(items: [testWorkerOwed()]));
      final c = await pumpWork(t, work: work, size: const Size(360, 1800), path: Routes.myJobs);
      await t.ensureVisible(btn('I received it'));
      await t.tap(btn('I received it'));
      await t.pumpAndSettle();
      expect(find.byType(FmwSheetBody), findsOneWidget);
      c.read(modeProvider.notifier).set(AppMode.employer);
      await t.pumpAndSettle();
      expect(find.byType(FmwSheetBody), findsNothing);
      expect(work.receivedRecords, isEmpty);
    });

    test('Hiring screens belong to the Hiring space and the reverse', () {
      for (final p in [Routes.owed, Routes.attendancePath('p1'), Routes.postBlocked]) {
        expect(Routes.redirectFor(AppMode.seeker, p), Routes.seekerHome, reason: p);
        expect(Routes.redirectFor(AppMode.employer, p), isNull, reason: p);
      }
    });
  });

  group('nothing private in any 5a screen (item 38)', () {
    testWidgets('E12, E15 and E07 hold no number, id, coordinate, tier number or other worker amount', (t) async {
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
        )
        ..applicantRows = [testRow(id: 'a1', status: AppStatus.accepted), testRow(id: 'a2', name: 'Anu M.', status: AppStatus.accepted)]
        ..compensation = owing([testOwed()]);
      await pumpWork(
        t,
        work: work,
        mode: AppMode.employer,
        backend: hiring(),
        posts: FakeEmployerJobs(posts: [testPost(start: feedAt(-8), confirmed: 2, status: PostStatus.filled)]),
        path: Routes.attendancePath('p1'),
      );
      await expectNothingPrivate(t, also: ['tier', 'Tier', 'late cancel']);
    });

    testWidgets('a fixture that adds a phone, a tier or an id key to a row is ignored by the parsers', (t) async {
      final item = EmployerOwedItem.fromJson({
        'record_id': 'r1',
        'application_id': 'a1',
        'job_id': 'p1',
        'job_title': 'Wedding waiter',
        'worker_name': 'Arun K.',
        'amount_inr': 200,
        'state': 'owed',
        'phone_e164': '+919999900077',
        'tier': 2,
        'worker_id': 'secret-worker',
      })!;
      expect(item.toString().contains('9999900077'), isFalse);
      expect(item.workerName, 'Arun K.');
    });
  });

  group('text size (item 39)', () {
    testWidgets('the cost, the tier text and the button label are on screen without scrolling at 130 percent on 360 dp', (t) async {
      final work = FakeWorkApi()..jobCancelPreviewValue = tier2();
      await pumpWork(
        t,
        work: work,
        mode: AppMode.employer,
        textScale: 1.3,
        size: const Size(360, 800),
        posts: FakeEmployerJobs(posts: [testPost(start: feedAt(5), confirmed: 3)]),
        path: Routes.postDetailPath('p1'),
      );
      await t.ensureVisible(find.bySemanticsLabel('Cancel job, opens the cost').first);
      await t.tap(find.bySemanticsLabel('Cancel job, opens the cost').first);
      await t.pumpAndSettle();
      const screen = Rect.fromLTWH(0, 0, 360, 800);
      for (final f in [find.textContaining('You will owe each confirmed worker Rs 200'), find.text('Total Rs 600 for 3 workers'), find.widgetWithText(FmwButton, 'Cancel job and owe Rs 600')]) {
        final r = t.getRect(f.first);
        expect(screen.contains(r.topLeft) && screen.contains(r.bottomRight), isTrue, reason: '$f at $r');
      }
    });

    for (final scale in [1.3, 2.0]) {
      testWidgets('the cancel sheet lays out at ${scale}x without overflow', (t) async {
        final work = FakeWorkApi()
          ..jobCancelPreviewValue = tier2()
          ..compensation = owing([testOwed(), testOwed(id: 'r2', app: 'a2', name: 'Anu M.')]);
        await pumpWork(
          t,
          work: work,
          mode: AppMode.employer,
          backend: hiring(),
          textScale: scale,
          size: const Size(360, 800),
          posts: FakeEmployerJobs(posts: [testPost(start: feedAt(5), confirmed: 3)]),
          path: Routes.postDetailPath('p1'),
        );
        await t.ensureVisible(find.bySemanticsLabel('Cancel job, opens the cost').first);
        await t.tap(find.bySemanticsLabel('Cancel job, opens the cost').first);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'cancel sheet');
      });

      testWidgets('E16 and the I paid sheet lay out at ${scale}x without overflow', (t) async {
        final work = FakeWorkApi()..compensation = owing([testOwed(), testOwed(id: 'r2', app: 'a2', name: 'Anu M.')]);
        await pumpWork(t, work: work, mode: AppMode.employer, backend: hiring(), textScale: scale, size: const Size(360, 800), path: Routes.post);
        expect(find.text('You cannot post right now'), findsOneWidget);
        expect(t.takeException(), isNull, reason: 'E16');
        await t.ensureVisible(btn('See who is owed'));
        await t.pump();
        await t.tap(btn('See who is owed'));
        await t.pumpAndSettle();
        await t.ensureVisible(btn('I paid').first);
        await t.tap(btn('I paid').first);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'I paid sheet');
      });

      testWidgets('K15 strip, K09 closed view and the I received it sheet at ${scale}x', (t) async {
        final work = FakeWorkApi(
          apps: [
            testApp(
              id: 'app-1',
              bucket: MyBucket.closed,
              status: AppStatus.jobCancelled,
              closedReason: ClosedReason.jobCancelled,
              compState: CompState.owed,
              compAmount: 200,
              rescueDay: '2026-11-22',
              jobStatus: 'cancelled',
            ),
          ],
        )..compensation = MyCompensation(worker: WorkerOwed(items: [testWorkerOwed(title: 'Wedding waiter at the big hall')]));
        await pumpWork(t, work: work, textScale: scale, size: const Size(360, 800), path: Routes.myJobs);
        expect(t.takeException(), isNull, reason: 'K08');
        await t.ensureVisible(btn('I received it'));
        await t.tap(btn('I received it'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'received sheet');
      });
    }
  });
}
