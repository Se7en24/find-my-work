import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/employer/job_models.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:find_my_work/data/work/work_models.dart';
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

/// Slice 6 round 1, employer side: "Paid confirmed x of y" (no per-worker answers),
/// rating the Came workers, the in-app note while the correction window is open.

Finder btn(String label) => find.widgetWithText(FmwButton, label);
Finder sheetBtn(String label) => find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(FmwButton, label));

FakeBackend hiring() => FakeBackend(
  me: testMe(
    mode: AppMode.employer,
    employer: const EmployerSummary(businessName: 'Hotel Anand', type: EmployerType.restaurant, areaId: 1, displayLabel: 'Hotel Anand', tier: 'established'),
  ),
);

ApplicantJob header({({int confirmed, int total})? paid = (confirmed: 2, total: 3)}) => ApplicantJob(
  jobId: 'p1',
  title: 'Waiter / server',
  startAt: feedAt(-30),
  endAt: feedAt(-24),
  neededCount: 3,
  confirmedCount: 3,
  backupCount: 0,
  backupFilled: 0,
  status: 'completed',
  completedAt: feedAt(-1),
  paidConfirmed: paid,
);

ApplicantRow came(String id, String name, {bool canRate = true, bool rated = false, bool disputed = false}) => testRow(
  id: id,
  name: name,
  status: AppStatus.attended,
  attendance: AttendanceOutcome.attended,
  canCorrectUntil: feedAt(40),
  canRate: canRate,
  rated: rated,
  rateUntil: feedAt(150),
  disputed: disputed,
);

Future<ProviderContainer> openPost(WidgetTester t, FakeWorkApi work, {double scale = 1.0, Size size = const Size(360, 2400)}) => pumpWork(
  t,
  work: work,
  mode: AppMode.employer,
  backend: hiring(),
  textScale: scale,
  size: size,
  posts: FakeEmployerJobs(posts: [testPost(start: feedAt(-30), status: PostStatus.ended, confirmed: 3, completedAt: feedAt(-1))]),
  path: Routes.postDetailPath('p1'),
);

FakeWorkApi work3({bool disputed = false, ({int confirmed, int total})? paid = (confirmed: 2, total: 3)}) => FakeWorkApi()
  ..job = header(paid: paid)
  ..applicantRows = [
    came('a1', 'Arun K.', disputed: disputed),
    came('a2', 'Anu M.'),
    testRow(id: 'a3', name: 'Ravi S.', status: AppStatus.noShow, attendance: AttendanceOutcome.noShow, canCorrectUntil: feedAt(40)),
  ];

void main() {
  setUpAll(loadAnekFont);

  group('Paid confirmed x of y (UX 2.6)', () {
    testWidgets('the count and the hint, and nothing about who answered', (t) async {
      await openPost(t, work3());
      expect(find.text('Paid confirmed 2 of 3'), findsOneWidget);
      expect(find.text('Have you paid everyone? Pay directly, as agreed.'), findsOneWidget);
      expect(find.textContaining('Not yet'), findsNothing);
      await expectNothingPrivate(t);
    });

    testWidgets('the info icon opens the sheet', (t) async {
      final c = await openPost(t, work3());
      expect(c, isNotNull);
      final info = find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'What does Paid confirmed mean?');
      await t.tap(info.first);
      await t.pumpAndSettle();
      expect(find.text('What is this?'), findsOneWidget);
      expect(find.textContaining('We do not check payments.'), findsOneWidget);
      expect(find.textContaining('Workers who have not answered are not counted.'), findsOneWidget);
    });

    testWidgets('no line while the server sends no count', (t) async {
      await openPost(t, work3(paid: null));
      expect(find.textContaining('Paid confirmed'), findsNothing);
    });
  });

  group('rating the Came workers', () {
    testWidgets('only Came workers are listed, with their state', (t) async {
      final work = work3();
      work.applicantRows = [came('a1', 'Arun K.'), came('a2', 'Anu M.', canRate: false, rated: true), came('a4', 'Mia P.', canRate: false), work.applicantRows.last];
      await openPost(t, work);
      expect(find.text('Rate your workers'), findsOneWidget);
      expect(find.text('Arun K.'), findsOneWidget);
      expect(find.text('You rated this worker.'), findsOneWidget);
      expect(find.text('Rating closed.'), findsOneWidget);
      expect(find.text('Ravi S.'), findsNothing, reason: 'a No-show is not rated');
    });

    testWidgets('Rate opens the sheet with the employer-side tags, "1 of 2", and Send passes stars and tag; then the next worker', (t) async {
      final work = work3();
      await openPost(t, work);
      await t.tap(btn('Rate').first);
      await t.pumpAndSettle();
      expect(find.text('Rate Arun K.'), findsOneWidget);
      expect(find.text('1 of 2'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('star5')));
      await t.pumpAndSettle();
      for (final w in ['On time', 'Hard-working', 'Polite', 'Skilled']) {
        expect(find.widgetWithText(FmwFilterChip, w), findsOneWidget, reason: w);
      }
      expect(find.widgetWithText(FmwFilterChip, 'Paid on time'), findsNothing);
      await t.tap(find.widgetWithText(FmwFilterChip, 'Hard-working'));
      await t.pumpAndSettle();
      await t.tap(sheetBtn('Send rating'));
      await t.pumpAndSettle();
      expect(work.submitted.first, (app: 'a1', stars: 5, tag: 'hard_working'));
      expect(find.text('Rate Anu M.'), findsOneWidget);
      expect(find.text('2 of 2'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('star3')));
      await t.pumpAndSettle();
      await t.tap(sheetBtn('Send rating'));
      await t.pumpAndSettle();
      expect(work.submitted.length, 2);
      expect(find.byType(RatingSheet), findsNothing);
      expect(find.textContaining('Rating sent. It stays private until'), findsOneWidget);
      expect(find.text('You rated this worker.'), findsNWidgets(2));
    });

    testWidgets('Not now leaves the rest open', (t) async {
      final work = work3();
      await openPost(t, work);
      await t.tap(btn('Rate').first);
      await t.pumpAndSettle();
      await t.tap(sheetBtn('Not now'));
      await t.pumpAndSettle();
      expect(work.submitted, isEmpty);
      expect(btn('Rate'), findsNWidgets(2));
    });

    testWidgets('privacy line names the worker, and says it cannot be changed', (t) async {
      await openPost(t, work3());
      await t.tap(btn('Rate').first);
      await t.pumpAndSettle();
      expect(find.textContaining('Your rating is private until Arun K. has rated you, or until'), findsOneWidget);
      expect(find.text('You cannot change it after you send it.'), findsOneWidget);
    });

    testWidgets('at 200 percent the list and the sheet lay out', (t) async {
      await openPost(t, work3(), scale: 2.0, size: const Size(360, 900));
      expect(t.takeException(), isNull);
      await t.scrollUntilVisible(btn('Rate').first, 200);
      await t.tap(btn('Rate').first);
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(t.getSize(sheetBtn('Send rating')).height, greaterThanOrEqualTo(48));
    });
  });

  group('the correction window note', () {
    testWidgets('shown while a dispute is open, with the date, and without a name or a reason', (t) async {
      await openPost(t, work3(disputed: true));
      expect(find.textContaining('A worker has asked us to look at an attendance mark. You can still change it until'), findsOneWidget);
      expect(find.textContaining('Arun'), findsOneWidget, reason: 'the name appears only in the worker row, not in the note');
      final note = find.textContaining('A worker has asked us');
      expect((t.widget<Text>(note).data ?? '').contains('Arun'), isFalse);
    });

    testWidgets('not shown when no mark is questioned', (t) async {
      await openPost(t, work3());
      expect(find.textContaining('A worker has asked us'), findsNothing);
    });
  });

  group('the applicant list', () {
    testWidgets('a Came worker row has Rate and then "You rated this worker."', (t) async {
      final work = work3();
      await pumpWork(
        t,
        work: work,
        mode: AppMode.employer,
        backend: hiring(),
        size: const Size(360, 2400),
        posts: FakeEmployerJobs(posts: [testPost(start: feedAt(-30), status: PostStatus.ended, confirmed: 3, completedAt: feedAt(-1))]),
        path: Routes.applicantsPath('p1'),
      );
      await t.tap(find.byType(FmwFilterChip).at(1));
      await t.pumpAndSettle();
      expect(btn('Rate'), findsNWidgets(2));
      await t.tap(btn('Rate').first);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('star4')));
      await t.pumpAndSettle();
      await t.tap(sheetBtn('Send rating'));
      await t.pumpAndSettle();
      expect(work.submitted.length, 1);
      expect(find.text('You rated this worker.'), findsOneWidget);
    });
  });
}
