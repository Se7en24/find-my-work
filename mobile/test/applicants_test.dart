import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/app/work_providers.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/employer/job_models.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/features/employer/applicants_screen.dart';
import 'package:find_my_work/features/employer/remove_sheet.dart';
import 'package:find_my_work/widgets/applicant_card.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:find_my_work/widgets/fmw_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';
import 'support/work_helpers.dart';

const _net = ApiError(ApiErrorCode.network);

Finder btn(String label) => find.widgetWithText(FmwButton, label);

FakeBackend employer({String tier = 'new'}) => FakeBackend(
  me: testMe(
    mode: AppMode.employer,
    employer: EmployerSummary(
      businessName: 'Hotel Anand',
      type: EmployerType.restaurant,
      areaId: 1,
      displayLabel: 'Hotel Anand',
      tier: tier,
    ),
  ),
);

ApplicantJob jobWith({int needed = 3, int confirmed = 0, int backups = 1, int filled = 0, bool held = false}) => ApplicantJob(
  jobId: 'p1',
  title: 'Wedding waiter',
  startAt: feedAt(48),
  endAt: feedAt(54),
  neededCount: needed,
  confirmedCount: confirmed,
  backupCount: backups,
  backupFilled: filled,
  underReview: held,
);

Future<ProviderContainer> openApplicants(
  WidgetTester t,
  FakeWorkApi work, {
  String tier = 'new',
  FakeLauncher? launcher,
  double textScale = 1.0,
  Size size = const Size(360, 1800),
}) => pumpWork(
  t,
  work: work,
  mode: AppMode.employer,
  backend: employer(tier: tier),
  launcher: launcher,
  textScale: textScale,
  size: size,
  posts: FakeEmployerJobs(posts: [testPost(id: 'p1', title: 'Wedding waiter', start: feedAt(48))]),
  path: Routes.applicantsPath('p1'),
);

Future<void> chip(WidgetTester t, String label) async {
  final f = find.widgetWithText(FmwFilterChip, label);
  await t.ensureVisible(f);
  await t.pump();
  await t.tap(f);
  await t.pumpAndSettle();
}

/// Taps [label] and lets the 5 second undo window run out.
Future<void> decideAndWait(WidgetTester t, String label) async {
  await t.tap(btn(label).first);
  await t.pump();
  await t.pump(const Duration(seconds: 5));
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAnekFont);

  group('E02 and E07 (item 20)', () {
    Future<ProviderContainer> posts(WidgetTester t, FakeWorkApi work, MyPost post) => pumpWork(
      t,
      work: work,
      mode: AppMode.employer,
      backend: employer(),
      posts: FakeEmployerJobs(posts: [post]),
    );

    testWidgets('real counts and "waiting"; "See applicants" with the count opens E08', (t) async {
      final work = FakeWorkApi()..applicantRows = [testRow(), testRow(id: 'a2', name: 'Binu M.')];
      await posts(t, work, testPost(id: 'p1', needed: 3, confirmed: 1, start: feedAt(48)));
      expect(find.text('Confirmed 1 of 3  2 waiting'), findsOneWidget);
      await t.tap(find.text('Waiter / server'));
      await t.pumpAndSettle();
      await t.ensureVisible(btn('See applicants, 2 waiting'));
      await t.tap(btn('See applicants, 2 waiting'));
      await t.pumpAndSettle();
      expect(find.byType(ApplicantsScreen), findsOneWidget);
    });

    testWidgets('no applicants: "See applicants" and no zero', (t) async {
      await posts(t, FakeWorkApi(), testPost(id: 'p1', start: feedAt(48)));
      expect(find.textContaining('waiting'), findsNothing);
      await t.tap(find.text('Waiter / server'));
      await t.pumpAndSettle();
      expect(btn('See applicants'), findsOneWidget);
    });

    testWidgets('a held post has no "See applicants"', (t) async {
      await posts(t, FakeWorkApi(), testPost(id: 'p1', status: PostStatus.underReview, held: true, start: feedAt(48)));
      await t.tap(find.text('Waiter / server'));
      await t.pumpAndSettle();
      expect(find.textContaining('See applicants'), findsNothing);
    });

    testWidgets('"Cancel job" with waiting applicants adds its line', (t) async {
      final work = FakeWorkApi()
        ..applicantRows = [testRow(), testRow(id: 'a2')]
        ..jobCancelPreviewValue = const JobCancelPreview(tier: 0, pendingCount: 2);
      await posts(t, work, testPost(id: 'p1', start: feedAt(48)));
      await t.tap(find.text('Waiter / server'));
      await t.pumpAndSettle();
      await t.ensureVisible(btn('Cancel job'));
      await t.tap(btn('Cancel job'));
      await t.pumpAndSettle();
      expect(find.text('2 people have applied. They will see that the job was cancelled.'), findsOneWidget);
    });
  });

  group('E08 header, chips and cards (items 21 to 23)', () {
    testWidgets('counts, chip counts, opens on Pending, oldest first as given', (t) async {
      final work = FakeWorkApi()
        ..job = jobWith(confirmed: 2, backups: 1, filled: 1)
        ..applicantRows = [testRow(name: 'Arun K.'), testRow(id: 'a2', name: 'Binu M.')];
      await openApplicants(t, work);
      expect(find.text('Confirmed 2 of 3. Backups 1 of 1.'), findsOneWidget);
      expect(find.widgetWithText(FmwFilterChip, 'Pending 2'), findsOneWidget);
      expect(find.widgetWithText(FmwFilterChip, 'Confirmed 0'), findsOneWidget);
      expect(find.widgetWithText(FmwFilterChip, 'Backups 0'), findsOneWidget);
      expect(find.widgetWithText(FmwFilterChip, 'Closed'), findsOneWidget);
      expect(t.getTopLeft(find.text('Arun K.')).dy, lessThan(t.getTopLeft(find.text('Binu M.')).dy));
    });

    testWidgets('full with backups open says so; empty list', (t) async {
      await openApplicants(t, FakeWorkApi()..job = jobWith(needed: 2, confirmed: 2));
      expect(find.text('All places are taken. Backups are open.'), findsOneWidget);
      expect(find.text('No applicants yet'), findsOneWidget);
      expect(find.text('Workers who apply show here.'), findsOneWidget);
    });

    testWidgets('card: name, pill, rating, jobs done hidden at 0, phrases, time; nothing private', (t) async {
      final work = FakeWorkApi()
        ..applicantRows = [
          testRow(notes: [ApplyNote.reachOnTime, ApplyNote.haveBike]),
          testRow(id: 'a2', name: 'Binu M.', pill: ReliabilityPill.low, rating: 4.8, ratingCount: 6, jobsDone: 3, notes: []),
        ];
      await openApplicants(t, work);
      expect(find.text('New'), findsOneWidget);
      expect(find.text('Low reliability'), findsOneWidget);
      expect(find.text('3 jobs done'), findsOneWidget);
      expect(find.textContaining('0 jobs'), findsNothing);
      expect(find.text('I can reach on time'), findsOneWidget);
      expect(find.text('I have a bike'), findsOneWidget);
      expect(find.text('4.8'), findsOneWidget);
      expect(find.text('Applied 2 hours ago.'), findsNWidgets(2));
      await expectNothingPrivate(t, also: ['Kottayam', 'reliability_label']);
      expect(work.count('contact'), 0);
    });

    test('a response that adds a phone, area, id or score is ignored by the parser', () {
      final row = ApplicantRow.fromJson({
        'application_id': 'a1',
        'status': 'pending',
        'display_name': 'Arun K.',
        'phone': '+919999900077',
        'area_name': 'Pala',
        'seeker_id': 'u-9',
        'scored_events': 4,
        'cancel_kind': 'late',
        'message': 'call me 9999900077',
        'notes': ['have_bike', 'call me'],
      })!;
      expect(row.notes, [ApplyNote.haveBike]);
      expect(row.toString(), isNot(contains('9999900077')));
    });

    testWidgets('the lock line follows the employer level and never names it', (t) async {
      final work = FakeWorkApi()..applicantRows = [testRow()];
      await openApplicants(t, work);
      expect(find.text('Number opens after you accept and they say they are coming.'), findsOneWidget);
      await expectNothingPrivate(t);
      await t.pumpWidget(const SizedBox());
      await openApplicants(t, FakeWorkApi()..applicantRows = [testRow()], tier: 'verified');
      expect(find.text('Number opens when you accept.'), findsOneWidget);
      await expectNothingPrivate(t);
    });
  });

  group('Accept and Reject (items 24 and 25)', () {
    testWidgets('nothing is sent for 5 seconds; then the call and the new-employer line', (t) async {
      final work = FakeWorkApi()..applicantRows = [testRow()];
      await openApplicants(t, work);
      await t.tap(btn('Accept'));
      await t.pump();
      expect(find.text('Accepting Arun K.'), findsOneWidget);
      expect(find.text('Sending in 5 seconds.'), findsOneWidget);
      await t.pump(const Duration(seconds: 4));
      expect(work.calls.where((c) => c.startsWith('decide')), isEmpty);
      await t.pump(const Duration(seconds: 1));
      await t.pumpAndSettle();
      expect(work.calls.where((c) => c.startsWith('decide')), ['decide:accept:a1']);
      expect(find.text('Arun K. is confirmed. You see their number after they say they are coming.'), findsOneWidget);
    });

    testWidgets('Undo: nothing is sent', (t) async {
      final work = FakeWorkApi()..applicantRows = [testRow()];
      await openApplicants(t, work);
      await t.tap(btn('Accept'));
      await t.pump();
      await t.tap(btn('Undo'));
      await t.pump(const Duration(seconds: 8));
      await t.pumpAndSettle();
      expect(work.calls.where((c) => c.startsWith('decide')), isEmpty);
      expect(btn('Accept'), findsOneWidget);
    });

    testWidgets('leaving the screen sends at once', (t) async {
      final work = FakeWorkApi()..applicantRows = [testRow()];
      final c = await openApplicants(t, work);
      await t.tap(btn('Reject'));
      await t.pump();
      c.read(routerProvider).pop();
      await t.pumpAndSettle();
      expect(work.calls.where((x) => x.startsWith('decide')), ['decide:reject:a1']);
    });

    testWidgets('sending the app to the background sends at once', (t) async {
      final work = FakeWorkApi()..applicantRows = [testRow()];
      await openApplicants(t, work);
      await t.tap(btn('Accept'));
      await t.pump();
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await t.pump(const Duration(milliseconds: 100));
      expect(work.calls.where((x) => x.startsWith('decide')), ['decide:accept:a1']);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
    });

    testWidgets('a waiting accept counts against the places; then "Accept as backup"; then full', (t) async {
      final work = FakeWorkApi()
        ..job = jobWith(needed: 1, backups: 1)
        ..applicantRows = [testRow(), testRow(id: 'a2', name: 'Binu M.'), testRow(id: 'a3', name: 'Chacko P.')];
      await openApplicants(t, work);
      expect(btn('Accept'), findsNWidgets(3));
      await t.tap(btn('Accept').first);
      await t.pump();
      expect(btn('Accept'), findsNothing);
      expect(btn('Accept as backup'), findsNWidgets(2));
      expect(find.text('All places are taken. This worker becomes a backup.'), findsNWidgets(2));
      await t.tap(btn('Accept as backup').first);
      await t.pump();
      expect(find.text('Spots and backups are full.'), findsOneWidget);
      expect(t.widget<FmwButton>(btn('Accept')).onPressed, isNull);
      expect(t.widget<FmwButton>(btn('Reject')).onPressed, isNotNull);
      await t.pump(const Duration(seconds: 6));
      await t.pumpAndSettle();
    });

    testWidgets('accept as backup says the backup line', (t) async {
      final work = FakeWorkApi()
        ..job = jobWith(needed: 1, confirmed: 1, backups: 1)
        ..applicantRows = [testRow()];
      await openApplicants(t, work);
      await decideAndWait(t, 'Accept as backup');
      expect(find.text('Arun K. is a backup. If a confirmed worker cancels, they take the place.'), findsOneWidget);
    });

    testWidgets('a trusted employer reads "You can call them now."', (t) async {
      await openApplicants(t, FakeWorkApi()..applicantRows = [testRow()], tier: 'established');
      await decideAndWait(t, 'Accept');
      expect(find.text('Arun K. is confirmed. You can call them now.'), findsOneWidget);
    });

    testWidgets('Reject: the result line and the worker leaves Pending', (t) async {
      final work = FakeWorkApi()..applicantRows = [testRow()];
      await openApplicants(t, work);
      await decideAndWait(t, 'Reject');
      expect(find.text('Arun K. was not selected.'), findsOneWidget);
      expect(find.byType(ApplicantCard), findsNothing);
      await chip(t, 'Closed');
      expect(find.text('Arun K., not selected'), findsOneWidget);
    });

    for (final (name, error, words) in [
      ('losing a race', ApiErrorCode.jobFull, 'Places changed while you were deciding. We updated the list.'),
      ('SEEKER_UNAVAILABLE', ApiErrorCode.seekerUnavailable, 'Arun K. cannot take this job right now. Choose someone else.'),
      ('held job', ApiErrorCode.jobUnderReview, 'You cannot accept for this job now.'),
      ('started job', ApiErrorCode.jobStarted, 'You cannot accept for this job now.'),
      ('inside the cut-off', ApiErrorCode.applicationsClosed, 'You cannot accept for this job now.'),
      ('withdrawn worker', ApiErrorCode.invalidState, 'This application is no longer there.'),
      ('no internet', ApiErrorCode.network, 'No internet. Your choice was not sent. Connect and try again.'),
    ]) {
      testWidgets('accept failure: $name', (t) async {
        final work = FakeWorkApi()
          ..applicantRows = [testRow()]
          ..decideError = ApiError(error);
        await openApplicants(t, work);
        await decideAndWait(t, 'Accept');
        expect(find.text(words), findsOneWidget);
        expect(btn('Accept'), findsOneWidget, reason: 'the card is back in Pending');
      });
    }

    testWidgets('first load fails offline: the line and Retry', (t) async {
      final work = FakeWorkApi()..applicantsError = _net;
      await openApplicants(t, work);
      expect(find.text('No internet. Connect to see your applicants.'), findsOneWidget);
      work
        ..applicantsError = null
        ..applicantRows = [testRow()];
      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();
      expect(find.text('Arun K.'), findsOneWidget);
    });
  });

  group('Confirmed, Backups and Closed (items 26, 27, 29)', () {
    ApplicantRow confirmedRow({ContactState contact = ContactState.waitingWorker, bool saidYes = false, bool canSwap = false}) =>
        testRow(status: AppStatus.accepted, contact: contact, saidYes: saidYes, canUnaccept: true, canSwap: canSwap);

    testWidgets('new employer before Yes: Waiting, no buttons, no number; after Yes: Said yes and contact', (t) async {
      final work = FakeWorkApi()..applicantRows = [confirmedRow()];
      final launcher = FakeLauncher();
      final c = await openApplicants(t, work, launcher: launcher);
      expect(find.text('Waiting for Arun to confirm.'), findsOneWidget);
      expect(find.text('You see their number after they say they are coming.'), findsOneWidget);
      expect(find.text('Waiting'), findsOneWidget);
      expect(find.textContaining('Call'), findsNothing);
      expect(find.textContaining('WhatsApp'), findsNothing);
      await expectNothingPrivate(t);
      work.applicantRows = [confirmedRow(contact: ContactState.available, saidYes: true)];
      await c.read(applicantsProvider('p1').notifier).refresh();
      await t.pumpAndSettle();
      expect(find.text('Said yes'), findsOneWidget);
      expect(btn('Call Arun'), findsOneWidget);
      expect(btn('WhatsApp Arun'), findsOneWidget);
      expect(work.count('contact'), 0);
      await t.tap(btn('Call Arun'));
      await t.pumpAndSettle();
      expect(launcher.opened, ['dial:$fakeNumber']);
      await expectNothingPrivate(t);
    });

    testWidgets('trusted employer has the buttons from acceptance', (t) async {
      await openApplicants(t, FakeWorkApi()..applicantRows = [confirmedRow(contact: ContactState.available)], tier: 'verified');
      expect(btn('Call Arun'), findsOneWidget);
      expect(find.text('Said yes'), findsNothing);
    });

    testWidgets('expired contact and a held job', (t) async {
      await openApplicants(t, FakeWorkApi()..applicantRows = [confirmedRow(contact: ContactState.expired)]);
      expect(find.text('Contact closed. Phone numbers are shared only until 48 hours after the job.'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await openApplicants(
        t,
        FakeWorkApi()
          ..job = jobWith(held: true)
          ..applicantRows = [confirmedRow(contact: ContactState.none)],
      );
      expect(find.text('Under review'), findsOneWidget);
      expect(btn('Call Arun'), findsNothing);
    });

    testWidgets('backups: the header, the number in line, no contact and no actions', (t) async {
      final work = FakeWorkApi()..applicantRows = [testRow(status: AppStatus.backup, backupPosition: 1)];
      await openApplicants(t, work);
      await chip(t, 'Backups 1');
      expect(find.textContaining('Backups wait in order.'), findsOneWidget);
      expect(find.text('Backup #1'), findsOneWidget);
      expect(find.text('Contact opens if a place opens.'), findsOneWidget);
      expect(find.byType(FmwButton), findsNWidgets(1), reason: 'only "How backups work"');
    });

    testWidgets('"How backups work" opens once and is remembered', (t) async {
      await openApplicants(t, FakeWorkApi()..applicantRows = [testRow()]);
      await t.tap(btn('How backups work'));
      await t.pumpAndSettle();
      await t.tap(btn('Got it'));
      await t.pumpAndSettle();
      expect(btn('How backups work'), findsNothing);
    });

    testWidgets('Swap in backup only with the flag and a backup', (t) async {
      final backup = testRow(id: 'b1', name: 'Divya P.', status: AppStatus.backup, backupPosition: 1);
      await openApplicants(t, FakeWorkApi()..applicantRows = [confirmedRow(), backup]);
      await chip(t, 'Confirmed 1');
      expect(find.textContaining('Swap in'), findsNothing);
      await t.pumpWidget(const SizedBox());
      await openApplicants(t, FakeWorkApi()..applicantRows = [confirmedRow(canSwap: true)]);
      expect(find.textContaining('Swap in'), findsNothing, reason: 'no backup');
      await t.pumpWidget(const SizedBox());
      final work = FakeWorkApi()..applicantRows = [confirmedRow(canSwap: true), backup];
      await openApplicants(t, work);
      await t.tap(btn('Swap in Divya P.'));
      await t.pumpAndSettle();
      expect(find.text('Swap in Divya P.?'), findsOneWidget);
      expect(find.textContaining('Arun K. moves to standby.'), findsOneWidget);
      await t.tap(btn('Swap'));
      await t.pumpAndSettle();
      expect((work.lastReason, work.lastPreferred), ('unconfirmed', 'b1'));
    });

    testWidgets('a worker cancel shows as "cancelled" with no kind or reason; the promoted backup is on Confirmed', (t) async {
      final backup = testRow(id: 'b1', name: 'Divya P.', status: AppStatus.backup, backupPosition: 1);
      final work = FakeWorkApi()..applicantRows = [confirmedRow(), backup];
      final c = await openApplicants(t, work);
      work.applicantRows = [
        testRow(status: AppStatus.withdrawn),
        testRow(id: 'b1', name: 'Divya P.', status: AppStatus.accepted, contact: ContactState.waitingWorker),
      ];
      await c.read(applicantsProvider('p1').notifier).refresh();
      await t.pumpAndSettle();
      await chip(t, 'Confirmed 1');
      expect(find.text('Divya P. moved up.'), findsOneWidget);
      await chip(t, 'Closed');
      expect(find.text('Arun K., cancelled'), findsOneWidget);
      expect(find.text('Arun K. cancelled.'), findsOneWidget);
      expect(find.textContaining('late'), findsNothing);
      expect(find.textContaining('early'), findsNothing);
      expect(find.bySemanticsLabel('Applicants updated.'), findsOneWidget);
    });
  });

  group('E14 remove a worker (item 28)', () {
    const reasons = ['not_responding', 'found_other_worker', 'worker_asked', 'schedule_change', 'emergency', 'other'];
    RemovePreview preview(int tier, {bool available = true, int amount = 0, String? backup}) => RemovePreview(
      tier: tier,
      workerName: 'Arun K.',
      available: available,
      amountInr: amount,
      capInr: 300,
      backupMovesUp: backup != null,
      backupName: backup,
      reasons: reasons,
    );

    Future<FakeWorkApi> openRemove(WidgetTester t, RemovePreview p, {FakeWorkApi? work}) async {
      final w = work ?? FakeWorkApi();
      w
        ..applicantRows = [testRow(status: AppStatus.accepted, canUnaccept: true, contact: ContactState.waitingWorker)]
        ..removePreviewValue = p;
      await openApplicants(t, w);
      await t.tap(btn('Remove from job'));
      await t.pumpAndSettle();
      return w;
    }

    testWidgets('tiers 0 to 3 show the server tier text', (t) async {
      for (final (p, words, button) in [
        (preview(0), 'Free to remove. Arun K. will be told. No cost to you.', 'Remove Arun K.'),
        (preview(1), 'This is under 24 hours before the start. It is recorded on your profile. You do not pay Arun K.', 'Remove Arun K.'),
        (preview(2, amount: 200), 'You may owe Arun K. Rs 200, a quarter of the pay, up to Rs 300.', 'Remove and owe Rs 200'),
        (preview(3, amount: 300), 'You may owe Arun K. Rs 300, half of the pay, up to Rs 300.', 'Remove and owe Rs 300'),
      ]) {
        await openRemove(t, p);
        expect(find.textContaining(words), findsOneWidget, reason: words);
        expect(find.textContaining('..'), findsNothing);
        expect(btn(button), findsOneWidget, reason: button);
        expect(find.text('Arun will be told. They are not blamed and their reliability is not affected.'), findsOneWidget);
        await t.pumpWidget(const SizedBox());
      }
    });

    testWidgets('tiers 2 and 3 switched off: contact support, only Close, nothing sent', (t) async {
      final work = await openRemove(t, preview(2, available: false, amount: 200));
      expect(find.text('It is too close to the start to remove Arun K. here. Contact support.'), findsOneWidget);
      expect(find.textContaining('Remove and owe'), findsNothing);
      expect(find.text('Why?'), findsNothing);
      await t.tap(btn('Close'));
      await t.pumpAndSettle();
      expect(work.count('unaccept'), 0);
    });

    testWidgets('a reason is required; success with a backup', (t) async {
      final work = await openRemove(t, preview(0, backup: 'Divya P.'));
      expect(find.text('Divya P. moves up to take the place.'), findsOneWidget);
      expect(t.widget<FmwButton>(btn('Remove Arun K.')).onPressed, isNull);
      await t.tap(find.text('Not responding'));
      await t.pump();
      await t.tap(btn('Remove Arun K.'));
      await t.pumpAndSettle();
      expect((work.count('unaccept'), work.lastReason), (1, 'not_responding'));
      expect(find.text('Arun K. removed. Divya P. moved up.'), findsOneWidget);
    });

    testWidgets('success with nobody waiting', (t) async {
      await openRemove(t, preview(1));
      expect(find.text('Nobody is on standby. The place opens again for new workers.'), findsOneWidget);
      await t.tap(find.text('Job details changed'));
      await t.pump();
      await t.tap(btn('Remove Arun K.'));
      await t.pumpAndSettle();
      expect(find.text('Arun K. removed. The place is open again.'), findsOneWidget);
    });

    testWidgets('the tier changes while the sheet is open: new words, and the button does not send', (t) async {
      final work = await openRemove(t, preview(0));
      await t.tap(find.text('Other'));
      await t.pump();
      work.removePreviewValue = preview(1);
      await t.tap(btn('Remove Arun K.'));
      await t.pumpAndSettle();
      expect(find.text('This changed because time passed.'), findsOneWidget);
      expect(find.textContaining('This is under 24 hours'), findsOneWidget);
      expect(work.count('unaccept'), 0);
      await t.tap(btn('Remove Arun K.'));
      await t.pumpAndSettle();
      expect(work.count('unaccept'), 1);
    });

    testWidgets('the open sheet asks again by itself', (t) async {
      final work = await openRemove(t, preview(1));
      work.removePreviewValue = preview(2, available: false);
      await t.pump(const Duration(seconds: 31));
      await t.pumpAndSettle();
      expect(find.text('This changed because time passed.'), findsOneWidget);
      expect(find.textContaining('Contact support.'), findsOneWidget);
    });

    for (final (name, code, words) in [
      ('already cancelled', ApiErrorCode.invalidState, 'Arun K. already cancelled.'),
      ('gone', ApiErrorCode.notFound, 'This application is no longer there.'),
      ('offline', ApiErrorCode.network, 'No internet. Your details are still here. Connect and try again.'),
    ]) {
      testWidgets('error: $name', (t) async {
        final work = FakeWorkApi()..unacceptError = ApiError(code);
        await openRemove(t, preview(0), work: work);
        await t.tap(find.text('Other'));
        await t.pump();
        await t.tap(btn('Remove Arun K.'));
        await t.pumpAndSettle();
        expect(find.text(words), findsOneWidget);
        expect(find.byType(RemoveSheet), findsOneWidget);
      });
    }

    testWidgets('REMOVAL_UNAVAILABLE turns the sheet into "contact support"', (t) async {
      final work = FakeWorkApi()..unacceptError = const ApiError(ApiErrorCode.removalUnavailable);
      await openRemove(t, preview(0), work: work);
      await t.tap(find.text('Other'));
      await t.pump();
      await t.tap(btn('Remove Arun K.'));
      await t.pumpAndSettle();
      expect(find.textContaining('Contact support.'), findsOneWidget);
    });
  });

  testWidgets('200 percent: applicants and the remove sheet lay out', (t) async {
    final work = FakeWorkApi()
      ..applicantRows = [
        testRow(name: 'Bartholomewmathews K.', rating: 4.8, ratingCount: 6, jobsDone: 12, notes: ApplyNote.values),
        testRow(id: 'a2', status: AppStatus.accepted, contact: ContactState.available, canUnaccept: true, saidYes: true),
      ];
    await openApplicants(t, work, textScale: 2.0, size: const Size(360, 3000));
    expect(t.takeException(), isNull);
    await chip(t, 'Confirmed 1');
    expect(t.takeException(), isNull);
    await t.ensureVisible(btn('Remove from job'));
    await t.tap(btn('Remove from job'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
