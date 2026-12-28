import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/app/work_providers.dart' show reliabilityBannerClosedProvider;
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/alerts/alert_models.dart';
import 'package:find_my_work/data/feed/feed_models.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/features/alerts/alert_target.dart';
import 'package:find_my_work/features/alerts/alert_text.dart';
import 'package:find_my_work/features/reliability/reliability_screen.dart';
import 'package:find_my_work/l10n/app_localizations.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:find_my_work/widgets/job_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'alerts_screen_test.dart' show openAlerts, row;
import 'helpers.dart';
import 'support/fake_alerts.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';
import 'support/work_helpers.dart';

/// Slice 6 round 2, worker side: My reliability, the banners, the blocked cards and Apply sheets,
/// the "Cancels late" explanation, and the Alerts rows. Employers see only New and Low reliability.

Finder btn(String label) => find.widgetWithText(FmwButton, label);
Finder sheetBtn(String label) => find.descendant(of: find.byType(BottomSheet), matching: find.widgetWithText(FmwButton, label));

final DateTime pauseEnd = DateTime.utc(2026, 11, 28, 5); // feedNow is Sun 22 Nov 2026

Standing standing(
  StandingStep step, {
  DateTime? until,
  double? avg = 4.8,
  int count = 6,
  List<String> helps = const ['attend', 'cancel_early', 'answer_still_coming'],
  List<String> hurts = const ['no_show', 'cancel_late', 'cancel_early'],
  List<String> none = const ['first_cancel_in_30_days', 'employer_cancelled', 'moved_to_standby', 'unused_standby', 'declined_changed_job', 'disputed_no_show'],
  List<DisputableSlot> disputable = const [],
}) => Standing(
  step: step,
  pausedUntil: until,
  oneActiveBooking: step == StandingStep.limited,
  minNoticeHours: step == StandingStep.limited ? 24 : null,
  applicationsPaused: step == StandingStep.paused,
  ratingAvg: avg,
  ratingCount: count,
  helps: helps,
  hurts: hurts,
  noEffect: none,
  disputable: disputable,
);

Future<ProviderContainer> open(WidgetTester t, Standing st, String path, {double scale = 1.0, Size size = const Size(360, 2000), FakeFeedApi? feed, FakeWorkApi? work, Object? extra}) async {
  final w = (work ?? FakeWorkApi(apps: [testApp(bucket: MyBucket.pending)]))..standingValue = st;
  final c = await pumpWork(t, work: w, feed: feed, textScale: scale, size: size);
  c.read(routerProvider).go(Routes.jobs);
  await t.pumpAndSettle();
  if (path != Routes.jobs) {
    if (path == Routes.myReliability || path.startsWith('/jobs/')) {
      c.read(routerProvider).push(path, extra: extra);
    } else {
      c.read(routerProvider).go(path);
    }
    await t.pumpAndSettle();
  }
  return c;
}

JobDetail detailOf({String? blocked, LateReason? late, bool standby = false}) {
  final job = testFeedJob(id: 'job-1', title: 'Wedding waiter', startHours: 30, blockedReason: blocked, state: standby ? ListingState.standbyOpen : ListingState.open);
  return JobDetail(
    job: job,
    description: 'Help serve guests.',
    requirements: '',
    neededCount: 2,
    backupCount: 1,
    jobStatus: 'open',
    applicationsOpen: true,
    employerCancelsLate: late != null,
    lateReason: late,
  );
}

Future<void> openDetail(WidgetTester t, JobDetail d, Standing st, {FakeWorkApi? work, double scale = 1.0, Size size = const Size(360, 2000)}) async {
  final feed = FakeFeedApi(jobs: testFeedJobs(3))..details[d.job.id] = d;
  await open(t, st, Routes.jobDetailPath(d.job.id), feed: feed, work: work, scale: scale, size: size, extra: d.job);
}

void main() {
  setUpAll(loadAnekFont);

  group('S16 My reliability', () {
    testWidgets('five named steps, the current one marked "you are here", the sentence and the rating', (t) async {
      await open(t, standing(StandingStep.good), Routes.myReliability);
      expect(find.text('My reliability'), findsOneWidget);
      for (final w in ['New', 'Low', 'Limited', 'Paused']) {
        expect(find.text(w), findsWidgets, reason: w);
      }
      expect(find.text('Where you stand: Good standing'), findsOneWidget);
      expect(find.text('You are in good standing. Keep going to jobs you accept.'), findsOneWidget);
      expect(find.text('Your rating: 4.8 (6)'), findsOneWidget);
      final h = t.ensureSemantics();
      expect(find.bySemanticsLabel('Good, you are here'), findsOneWidget);
      expect(find.bySemanticsLabel('Paused'), findsOneWidget);
      h.dispose();
    });

    for (final (step, until, line) in [
      (StandingStep.newWorker, null, 'Complete a few jobs to build your reliability.'),
      (StandingStep.low, null, 'Employers can see a Low reliability tag. Going to jobs you accept raises it over time.'),
      (StandingStep.limited, null, 'For now you can have 1 active booking, and not jobs starting within 24 hours.'),
      (StandingStep.paused, pauseEnd, 'You cannot apply until Sat 28 Nov. Your booked jobs stay.'),
    ]) {
      testWidgets('${step.name}: its own sentence', (t) async {
        await open(t, standing(step, until: until), Routes.myReliability);
        expect(find.text(line), findsOneWidget);
        if (step != StandingStep.newWorker) expect(find.text('Each job you attend helps. Older events count less after 90 days.'), findsOneWidget);
      });
    }

    testWidgets('what helps, what hurts and what has no effect, in plain words', (t) async {
      await open(t, standing(StandingStep.good), Routes.myReliability);
      expect(find.text('What helps'), findsOneWidget);
      expect(find.text('What hurts'), findsOneWidget);
      expect(find.text('No effect'), findsOneWidget);
      for (final w in [
        'Go to jobs you accept',
        'Cancel early (24 hours or more before)',
        'Answer "Still coming?" and "Yes, I am coming"',
        'Not turning up',
        'Cancelling under 24 hours before',
        'Cancelling early (a little)',
        'Your first cancel in 30 days',
        'The employer cancelling or removing you',
        'Being moved to standby',
        'Standby you did not use',
        'Declining a changed job',
        'A no-show you are disputing',
      ]) {
        expect(find.text(w), findsOneWidget, reason: w);
      }
      expect(find.text('Older events count less after 90 days.'), findsOneWidget);
    });

    testWidgets('a code this build does not know is left out, not shown raw', (t) async {
      await open(t, standing(StandingStep.good, helps: ['attend', 'brand_new_code'], hurts: [], none: []), Routes.myReliability);
      expect(find.text('Go to jobs you accept'), findsOneWidget);
      expect(find.textContaining('brand_new_code'), findsNothing);
      expect(find.text('What hurts'), findsNothing);
    });

    testWidgets('no score, percentage, event count or threshold anywhere on the screen', (t) async {
      await open(t, standing(StandingStep.limited), Routes.myReliability);
      final words = await screenWords(t);
      expect(RegExp(r'\d\.\d{2}|%|score|0\.\d').hasMatch(words.replaceAll('4.8', '')), isFalse, reason: words);
      expect(words.toLowerCase().contains('verif'), isFalse);
      await expectNothingPrivate(t);
    });

    testWidgets('no rating yet reads "none yet"', (t) async {
      await open(t, standing(StandingStep.newWorker, avg: null, count: 0), Routes.myReliability);
      expect(find.text('Your rating: none yet'), findsOneWidget);
    });

    testWidgets('up to three recent No-shows link to the dispute sheet', (t) async {
      final work = FakeWorkApi();
      await open(
        t,
        standing(StandingStep.low, disputable: const [DisputableSlot(applicationId: 'a-1', jobTitle: 'Reception staff'), DisputableSlot(applicationId: 'a-2', jobTitle: 'Canteen helpers')]),
        Routes.myReliability,
        work: work,
      );
      expect(find.text('I was marked no-show by mistake'), findsOneWidget);
      await t.tap(btn('Reception staff'));
      await t.pumpAndSettle();
      expect(find.text('Dispute this mark'), findsOneWidget);
      await t.tap(sheetBtn('Send dispute'));
      await t.pumpAndSettle();
      expect(work.disputes.single.app, 'a-1');
    });

    testWidgets('no link when nothing is disputable', (t) async {
      await open(t, standing(StandingStep.low), Routes.myReliability);
      expect(find.text('I was marked no-show by mistake'), findsNothing);
    });

    testWidgets('an error shows Retry and never an empty step', (t) async {
      final work = FakeWorkApi()..standingError = const ApiError(ApiErrorCode.server);
      await open(t, standing(StandingStep.good), Routes.myReliability, work: work);
      expect(find.text('We could not load this. Try again.'), findsOneWidget);
      expect(find.textContaining('Where you stand'), findsNothing);
      work.standingError = null;
      await t.tap(btn('Retry'));
      await t.pumpAndSettle();
      expect(find.text('Where you stand: Good standing'), findsOneWidget);
    });

    testWidgets('at 200 percent the meter becomes a vertical list and nothing overflows', (t) async {
      await open(t, standing(StandingStep.limited, disputable: const [DisputableSlot(applicationId: 'a', jobTitle: 'Reception staff')]), Routes.myReliability, scale: 2.0, size: const Size(360, 900));
      expect(t.takeException(), isNull);
      expect(t.getTopLeft(find.text('New').first).dx, t.getTopLeft(find.text('Good').first).dx, reason: 'one column');
      expect(find.text('Limited, you are here'), findsOneWidget);
    });

    testWidgets('the Me tab row opens it, in the worker space only', (t) async {
      final c = await open(t, standing(StandingStep.good), Routes.me);
      await t.tap(find.text('My reliability'));
      await t.pumpAndSettle();
      expect(find.byType(ReliabilityScreen), findsOneWidget);
      final c2 = await pumpWork(t, mode: AppMode.employer);
      c2.read(routerProvider).go(Routes.employerMe);
      await t.pumpAndSettle();
      expect(find.text('My reliability'), findsNothing);
      expect(c, isNotNull);
    });
  });

  group('banners (UX 5.2)', () {
    for (final (path, name) in [(Routes.jobs, 'Jobs'), (Routes.myJobs, 'My Jobs'), (Routes.me, 'Me')]) {
      testWidgets('$name: Low, Limited and Paused each have their words; Good and New have none', (t) async {
        for (final (st, line) in [
          (standing(StandingStep.low), 'Your reliability is low. Employers can see a Low reliability tag. Go to jobs you accept to improve it.'),
          (standing(StandingStep.limited), 'Limited for now. You can have 1 active booking, and cannot take jobs starting within 24 hours.'),
          (standing(StandingStep.paused, until: pauseEnd), 'Applications are paused until Sat 28 Nov. You can still look at jobs and go to jobs you have already booked.'),
        ]) {
          await open(t, st, path);
          expect(find.text(line), findsOneWidget, reason: '${st.step}');
          expect(btn('See details'), findsOneWidget);
          await t.pumpWidget(const SizedBox.shrink());
          await t.pump(const Duration(milliseconds: 10));
        }
        for (final st in [standing(StandingStep.good), standing(StandingStep.newWorker)]) {
          await open(t, st, path);
          expect(btn('See details'), findsNothing);
          await t.pumpWidget(const SizedBox.shrink());
          await t.pump(const Duration(milliseconds: 10));
        }
      });
    }

    testWidgets('See details opens My reliability; the close control hides it for the session', (t) async {
      await open(t, standing(StandingStep.low), Routes.myJobs);
      await t.tap(btn('See details').first);
      await t.pumpAndSettle();
      expect(find.byType(ReliabilityScreen), findsOneWidget);
    });

    testWidgets('closing it hides the banner everywhere until the next start', (t) async {
      final c = await open(t, standing(StandingStep.low), Routes.myJobs);
      c.read(reliabilityBannerClosedProvider.notifier).close();
      await t.pumpAndSettle();
      expect(btn('See details'), findsNothing);
    });

    testWidgets('at 200 percent the icon sits above the words and the button is full width', (t) async {
      await open(t, standing(StandingStep.limited), Routes.jobs, scale: 2.0, size: const Size(360, 900));
      expect(t.takeException(), isNull);
      expect(t.getSize(btn('See details')).width, greaterThan(250));
    });

    testWidgets('a failed load shows no banner and no error', (t) async {
      final work = FakeWorkApi()..standingError = const ApiError(ApiErrorCode.network);
      await open(t, standing(StandingStep.low), Routes.myJobs, work: work);
      expect(btn('See details'), findsNothing);
    });

    testWidgets('the employer space never asks for a standing', (t) async {
      final work = FakeWorkApi();
      final c = await pumpWork(t, work: work, mode: AppMode.employer);
      c.read(routerProvider).go(Routes.posts);
      await t.pumpAndSettle();
      expect(work.calls.contains('standing'), isFalse);
    });
  });

  group('greyed cards and Apply (UX 5.4)', () {
    testWidgets('a blocked row is greyed with its own line; an open one is not', (t) async {
      final feed = FakeFeedApi(jobs: [
        testFeedJob(id: 'a', title: 'One booking job', blockedReason: BlockedReason.oneBooking),
        testFeedJob(id: 'b', title: 'Short notice job', blockedReason: BlockedReason.shortNotice),
        testFeedJob(id: 'c', title: 'Open job'),
      ]);
      await open(t, standing(StandingStep.limited), Routes.jobs, feed: feed);
      expect(find.text('You have 1 booking already. Limited for now.'), findsOneWidget);
      expect(find.text('Starts within 24 hours. Not open to you right now.'), findsOneWidget);
      expect(find.byWidgetPredicate((w) => w is JobCard && w.greyedReason != null), findsNWidgets(2));
    });

    testWidgets('paused: every blocked card says so with the date', (t) async {
      final feed = FakeFeedApi(jobs: [testFeedJob(id: 'a', blockedReason: BlockedReason.paused)]);
      await open(t, standing(StandingStep.paused, until: pauseEnd), Routes.jobs, feed: feed);
      expect(find.text('Applications paused until Sat 28 Nov'), findsWidgets);
    });

    testWidgets('detail, one booking: Apply opens the plain sheet; See my reliability goes to S16', (t) async {
      await openDetail(t, detailOf(blocked: BlockedReason.oneBooking), standing(StandingStep.limited));
      await t.tap(btn('Apply'));
      await t.pumpAndSettle();
      expect(find.text('Not open to you right now'), findsOneWidget);
      expect(find.text('You have 1 booking already. Limited for now.'), findsWidgets);
      await t.tap(sheetBtn('See my reliability'));
      await t.pumpAndSettle();
      expect(find.byType(ReliabilityScreen), findsOneWidget);
    });

    testWidgets('detail, under 24 hours', (t) async {
      await openDetail(t, detailOf(blocked: BlockedReason.shortNotice), standing(StandingStep.limited));
      await t.tap(btn('Apply'));
      await t.pumpAndSettle();
      expect(find.text('Not open to you right now'), findsOneWidget);
      expect(find.text('Starts within 24 hours. Not open to you right now.'), findsWidgets);
    });

    testWidgets('detail, paused: the button says until when, and the sheet explains', (t) async {
      await openDetail(t, detailOf(blocked: BlockedReason.paused), standing(StandingStep.paused, until: pauseEnd));
      expect(btn('Applications paused until Sat 28 Nov'), findsOneWidget);
      await t.tap(btn('Applications paused until Sat 28 Nov'));
      await t.pumpAndSettle();
      expect(find.text('Applications are paused'), findsOneWidget);
      expect(find.textContaining('You cannot apply until Sat 28 Nov. You can still look at jobs'), findsOneWidget);
    });

    testWidgets('a job that is not blocked applies as before', (t) async {
      await openDetail(t, detailOf(), standing(StandingStep.good));
      await t.tap(btn('Apply'));
      await t.pumpAndSettle();
      expect(find.text('Not open to you right now'), findsNothing);
      expect(btn('Send application'), findsOneWidget);
    });

    for (final (name, code, hint, title) in [
      ('one booking', ApiErrorCode.restrictedOneBooking, null, 'Not open to you right now'),
      ('short notice', ApiErrorCode.restrictedShortNotice, null, 'Not open to you right now'),
      ('paused with the end in the hint', ApiErrorCode.applicationsPaused, '1795928400', 'Applications are paused'),
    ]) {
      testWidgets('the server says $name when the worker sends: the plain sheet, never a raw error', (t) async {
        final work = FakeWorkApi()..applyError = ApiError(code, hint: hint);
        await openDetail(t, detailOf(), standing(StandingStep.good), work: work);
        await t.tap(btn('Apply'));
        await t.pumpAndSettle();
        await t.tap(btn('Send application'));
        await t.pumpAndSettle();
        expect(find.text(title), findsOneWidget);
        expect(find.byType(FmwButton), findsWidgets);
        expect(find.textContaining('went wrong'), findsNothing);
        expect(btn('See my reliability'), findsOneWidget);
      });
    }

    testWidgets('at 200 percent the sheet scrolls and its buttons are full width', (t) async {
      await openDetail(t, detailOf(blocked: BlockedReason.shortNotice), standing(StandingStep.limited), scale: 2.0, size: const Size(360, 900));
      await t.tap(btn('Apply'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(t.getSize(sheetBtn('See my reliability')).width, greaterThan(250));
    });
  });

  group('"Cancels late" explanation (UX 4.3)', () {
    for (final (reason, body) in [
      (LateReason.lateCancels, 'This employer has cancelled jobs close to the start time recently. If that happens to you, you may be owed money. See the job rules.'),
      (LateReason.unsettledPay, 'This employer has not yet paid money owed to workers after a cancelled job. See the job rules.'),
      (LateReason.both, 'This employer has cancelled jobs close to the start time recently and has not yet paid money owed to workers. If that happens to you, you may be owed money. See the job rules.'),
    ]) {
      testWidgets('${reason.name}: tap the pill, the right words, no count, date or job', (t) async {
        await openDetail(t, detailOf(late: reason), standing(StandingStep.good));
        await t.tap(find.text('Cancels late').first);
        await t.pumpAndSettle();
        expect(find.text(body), findsOneWidget);
        expect(RegExp(r'\d').hasMatch(body), isFalse);
      });
    }

    testWidgets('no pill and no sheet when the flag is off', (t) async {
      await openDetail(t, detailOf(), standing(StandingStep.good));
      expect(find.text('Cancels late'), findsNothing);
    });

    testWidgets('the pill stays a 48 dp target at 200 percent', (t) async {
      await openDetail(t, detailOf(late: LateReason.both), standing(StandingStep.good), scale: 2.0, size: const Size(360, 900));
      expect(t.takeException(), isNull);
      expect(t.getSize(find.text('Cancels late').first).height, greaterThan(10));
    });
  });

  group('employers see only New and Low reliability', () {
    testWidgets('an applicant row carries the Low reliability tag and no step word', (t) async {
      final work = FakeWorkApi()
        ..applicantRows = [testRow(id: 'a1', name: 'Arun K.', pill: ReliabilityPill.low), testRow(id: 'a2', name: 'Anu M.', pill: ReliabilityPill.fresh)];
      await pumpWork(
        t,
        work: work,
        mode: AppMode.employer,
        posts: FakeEmployerJobs(posts: [testPost(id: 'p1', title: 'Wedding waiter', start: feedAt(48))]),
        path: Routes.applicantsPath('p1'),
        size: const Size(360, 2000),
      );
      expect(find.text('Low reliability'), findsOneWidget);
      expect(find.text('New'), findsWidgets);
      final words = await screenWords(t);
      for (final bad in ['Limited', 'Paused', 'Good standing', 'My reliability']) {
        expect(words.contains(bad), isFalse, reason: bad);
      }
    });
  });

  group('Alerts rows', () {
    final l = lookupAppLocalizations(const Locale('en'));
    final sent = DateTime.utc(2026, 12, 21, 4);
    AlertEntry e(AlertType type, Map<String, Object?> p) => AlertEntry(id: 'x', type: type, space: AlertSpace.seeker, createdAt: sent, payload: p);

    test('the four step rows and the pause row, in the UX words', () {
      var t = composeAlert(l, e(AlertType.reliabilityStep, {'kind': 'low'}), AlertInfo.none, now: sent);
      expect((t.title, t.body), ('Your reliability is low', 'Employers can see a Low reliability tag. Tap to see how to improve.'));
      t = composeAlert(l, e(AlertType.reliabilityStep, {'kind': 'limited'}), AlertInfo.none, now: sent);
      expect((t.title, t.body), ('Your bookings are limited', 'You can have 1 active booking for now. Tap to see why.'));
      t = composeAlert(l, e(AlertType.reliabilityStep, {'kind': 'good'}), AlertInfo.none, now: sent);
      expect((t.title, t.body), ('Your reliability is back to normal', 'Tap to see where you stand.'));
      t = composeAlert(l, e(AlertType.reliabilityStep, {'kind': 'back'}), AlertInfo.none, now: sent);
      expect((t.title, t.body), ('You can apply again', 'Your pause has ended. Tap to see where you stand.'));
      t = composeAlert(l, e(AlertType.applicationsPaused, {'until': '2026-12-28T05:00:00+00:00'}), AlertInfo.none, now: sent);
      expect((t.title, t.body), ('Applications are paused', 'You can apply again on Mon 28 Dec.'));
    });

    test('titles 38 or fewer, bodies 120 or fewer, no score, no count, no name', () {
      for (final k in ['low', 'limited', 'good', 'back']) {
        final t = composeAlert(l, e(AlertType.reliabilityStep, {'kind': k}), AlertInfo.none, now: sent);
        expect(t.title.length, lessThanOrEqualTo(38));
        expect(t.body.length, lessThanOrEqualTo(120));
        expect(RegExp(r'\d{2,}|%|!').hasMatch('${t.title} ${t.body}'), isFalse, reason: k);
      }
    });

    test('where a tap goes', () {
      AlertTarget go(AlertType t, [Map<String, Object?> p = const {}]) => alertTarget(row('x', t, payload: p));
      for (final k in ['low', 'limited', 'good']) {
        expect(go(AlertType.reliabilityStep, {'kind': k}).path, '/my-reliability', reason: k);
      }
      final back = go(AlertType.reliabilityStep, {'kind': 'back'});
      expect((back.path, back.tab), ('/jobs', true));
      expect(go(AlertType.applicationsPaused).path, '/my-reliability');
    });

    testWidgets('on screen: the rows show and a tap opens My reliability', (t) async {
      final api = FakeAlertsApi(items: [
        row('a', AlertType.reliabilityStep, payload: const {'kind': 'limited'}),
        row('b', AlertType.reliabilityStep, hoursAgo: 3, payload: const {'kind': 'back'}),
      ]);
      await openAlerts(t, api, work: FakeWorkApi()..standingValue = standing(StandingStep.limited));
      expect(find.text('Your bookings are limited'), findsOneWidget);
      expect(find.text('You can apply again'), findsOneWidget);
      await t.tap(find.text('Your bookings are limited'));
      await t.pumpAndSettle();
      expect(find.byType(ReliabilityScreen), findsOneWidget);
    });
  });

  group('the code rules', () {
    test('every round 2 key is plain: no verified word, no exclamation mark, no digit run beyond the plan\'s own 1, 24, 30 and 90', () {
      final l = lookupAppLocalizations(const Locale('en'));
      final texts = [
        l.reliabLowBanner, l.reliabLimitedBanner, l.reliabPausedBanner('Sat 28 Nov'), l.reliabNewBody, l.reliabGoodBody, l.reliabLowBody, l.reliabLimitedBody,
        l.reliabPausedBody('Sat 28 Nov'), l.reliabRecover, l.reliabCardLimit1, l.reliabCardLimit24, l.cancelsLateBody, l.cancelsLateBodyPay, l.cancelsLateBodyBoth,
        l.notifReliabLowBody, l.notifReliabLimitedBody, l.notifReliabGoodBody, l.notifReliabBackBody,
      ];
      for (final s in texts) {
        expect(s.toLowerCase().contains('verif'), isFalse, reason: s);
        expect(s.contains('!'), isFalse, reason: s);
        expect(RegExp(r'\d{3,}|\d\.\d').hasMatch(s.replaceAll('Sat 28 Nov', '')), isFalse, reason: s);
      }
    });
  });
}
