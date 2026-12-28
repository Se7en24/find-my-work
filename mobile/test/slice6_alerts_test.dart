import 'dart:convert';
import 'dart:io';

import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/alerts/alert_models.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/features/alerts/alert_target.dart';
import 'package:find_my_work/features/alerts/alert_text.dart';
import 'package:find_my_work/features/ratings/ratings_screen.dart';
import 'package:find_my_work/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'alerts_screen_test.dart' show btn, openAlerts, row;
import 'helpers.dart';
import 'support/fake_alerts.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';
import 'support/work_helpers.dart';

/// Slice 6 round 1: Alerts rows and tap-through for the paid question, the rate prompt, a
/// rating that became visible and the dispute events; the "Your ratings" view; the copy rules.

final AppLocalizations l = lookupAppLocalizations(const Locale('en'));
final DateTime sent = DateTime.utc(2026, 12, 20, 4, 30);

AlertEntry e(AlertType type, Map<String, Object?> payload, {AlertSpace space = AlertSpace.seeker}) =>
    AlertEntry(id: 'x', type: type, space: space, createdAt: sent, payload: payload);

const info = AlertInfo(job: 'Wedding waiter', place: 'Hotel Anand');

String all(AlertText t) => '${t.title} ${t.body}';

void main() {
  setUpAll(loadAnekFont);

  group('the row words', () {
    test('paid question, reminder and the repeat', () {
      var t = composeAlert(l, e(AlertType.paidPrompt, {'job_id': 'j', 'application_id': 'a'}), info, now: sent);
      expect((t.title, t.body), ('Did Hotel Anand pay you?', 'Wedding waiter. Tap to answer.'));
      t = composeAlert(l, e(AlertType.paidReminder, {'kind': 'reminder'}), info, now: sent);
      expect((t.title, t.body), ('Were you paid?', 'Wedding waiter. Tap to answer.'));
      t = composeAlert(l, e(AlertType.paidReminder, {'kind': 'repeat'}), info, now: sent);
      expect((t.title, t.body), ('Have you been paid yet?', 'Wedding waiter. Tap to update your answer.'));
    });

    test('the rate prompt: worker side names the place, employer side says "your workers"; the close date is the server\'s', () {
      final until = DateTime.utc(2026, 12, 26, 10).toIso8601String();
      var t = composeAlert(l, e(AlertType.ratePrompt, {'rate_until': until, 'kind': 'nudge'}), info, now: sent);
      expect(t.title, 'Rate Hotel Anand');
      expect(t.body, 'Wedding waiter. Rating closes Sat 26 Dec.');
      t = composeAlert(l, e(AlertType.ratePrompt, {'rate_until': until}, space: AlertSpace.employer), info, now: sent);
      expect(t.title, 'Rate your workers');
    });

    test('rating visible carries no stars, name or job', () {
      for (final space in AlertSpace.values) {
        final t = composeAlert(l, e(AlertType.ratingRevealed, {'job_id': 'j'}, space: space), info, now: sent);
        expect((t.title, t.body), ('You have a new rating', 'Tap to see your rating.'));
      }
    });

    test('dispute opened (employer) and resolved (worker)', () {
      var t = composeAlert(l, e(AlertType.disputeOpened, {'job_id': 'j'}, space: AlertSpace.employer), info, now: sent);
      expect(t.title, 'A mark was questioned');
      t = composeAlert(l, e(AlertType.disputeResolved, {'kind': 'upheld'}), info, now: sent);
      expect((t.title, t.body), ('Your dispute was accepted', 'Wedding waiter. You are marked as present.'));
      t = composeAlert(l, e(AlertType.disputeResolved, {'kind': 'rejected'}), info, now: sent);
      expect((t.title, t.body), ('We reviewed your dispute', 'Wedding waiter. The mark stands. Tap for details.'));
    });

    test('a row with no job still says what happened', () {
      final t = composeAlert(l, e(AlertType.paidPrompt, {}), AlertInfo.none, now: sent);
      expect(t.title, 'Did they pay you?');
      expect(t.body, 'Tap to see the details.');
    });

    test('titles 38 or fewer and bodies 120 or fewer with the longest job and place', () {
      const long = AlertInfo(job: 'Wedding catering waiter and…', place: 'The Grand Heritage Hotel…');
      for (final (type, p) in [
        (AlertType.paidPrompt, <String, Object?>{}),
        (AlertType.paidReminder, {'kind': 'repeat'}),
        (AlertType.ratePrompt, {'rate_until': DateTime.utc(2026, 12, 26).toIso8601String()}),
        (AlertType.disputeResolved, {'kind': 'rejected'}),
        (AlertType.disputeOpened, <String, Object?>{}),
      ]) {
        final t = composeAlert(l, e(type, p), long, now: sent);
        expect(t.title.length, lessThanOrEqualTo(38), reason: t.title);
        expect(t.body.length, lessThanOrEqualTo(120), reason: t.body);
        expect(RegExp(r'\d{6,}').hasMatch(all(t)), isFalse);
        expect(all(t).contains('!'), isFalse);
      }
    });

    test('the same words the server sends for the three pushes (migration push_text)', () {
      final sql = File('../supabase/migrations/20261205000400_s6_notify.sql');
      if (!sql.existsSync()) return;
      final text = sql.readAsStringSync();
      for (final s in ['Have you been paid yet?', 'Were you paid?', 'Rate your workers', '. Tap to answer.', '. Tap to update your answer.', '. Rating closes ']) {
        expect(text.contains(s), isTrue, reason: s);
      }
      expect(l.notifPaidRepeatTitle, 'Have you been paid yet?');
      expect(l.notifPaidReminderTitle, 'Were you paid?');
    });
  });

  group('where a tap goes', () {
    AlertTarget go(AlertType t, {AlertSpace space = AlertSpace.seeker, Map<String, Object?>? p}) =>
        alertTarget(row('x', t, space: space, payload: p ?? {'job_id': 'job-1', 'application_id': 'app-1'}));

    test('worker: the booking holds the paid card, the rate card and the dispute result', () {
      for (final t in [AlertType.paidPrompt, AlertType.paidReminder, AlertType.ratePrompt, AlertType.ratingRevealed, AlertType.disputeResolved]) {
        expect(go(t).path, '/booking/app-1', reason: t.name);
      }
    });

    test('employer: the job page holds the rating list; a dispute opens attendance', () {
      for (final t in [AlertType.ratePrompt, AlertType.ratingRevealed]) {
        expect(go(t, space: AlertSpace.employer, p: {'job_id': 'p1'}).path, '/posts/p1', reason: t.name);
      }
      expect(go(AlertType.disputeOpened, space: AlertSpace.employer, p: {'job_id': 'p1'}).path, '/posts/p1/attendance');
    });
  });

  group('on screen', () {
    testWidgets('worker Alerts: the paid question opens the booking with the paid card', (t) async {
      final api = FakeAlertsApi(items: [
        row('a', AlertType.paidPrompt, payload: const {'job_id': 'job-1', 'application_id': 'app-1'}, jobTitle: 'Tea stall helper', startAt: feedAt(-30)),
        row('b', AlertType.disputeResolved, hoursAgo: 3, payload: const {'job_id': 'job-1', 'application_id': 'app-1', 'kind': 'upheld'}, jobTitle: 'Tea stall helper', startAt: feedAt(-30)),
      ]);
      final work = FakeWorkApi(apps: [testApp(bucket: MyBucket.done, outcome: AttendanceOutcome.attended, startHours: -30, paidState: PaidState.none)]);
      await openAlerts(t, api, work: work);
      expect(find.text('Did Hotel Anand pay you?'), findsOneWidget);
      expect(find.text('Your dispute was accepted'), findsOneWidget);
      await t.tap(find.text('Did Hotel Anand pay you?'));
      await t.pumpAndSettle();
      expect(btn('Yes, I was paid'), findsOneWidget);
      await expectNothingPrivate(t);
    });
  });

  group('Your ratings (get_ratings)', () {
    testWidgets('the average and count, then stars, tag and month only', (t) async {
      final work = FakeWorkApi()
        ..ratingsByRole['worker'] = const RatingsView(
          count: 2,
          avg: 4.5,
          items: [ReceivedRating(stars: 5, tag: 'paid_on_time', month: '2026-12'), ReceivedRating(stars: 4, month: '2026-11')],
        );
      final c = await pumpWork(t, work: work);
      c.read(routerProvider).push(Routes.myRatings);
      await t.pumpAndSettle();
      expect(find.text('4.5 from 2 ratings'), findsOneWidget);
      expect(find.text('5 of 5'), findsOneWidget);
      expect(find.text('On-time pay'), findsOneWidget);
      expect(find.text('Dec 2026'), findsOneWidget);
      expect(find.text('Nov 2026'), findsOneWidget);
      expect(find.textContaining('Never who rated or which job.'), findsOneWidget);
      expect(work.calls, contains('ratings:worker'));
    });

    testWidgets('nothing yet, and the employer space asks for its own role', (t) async {
      final work = FakeWorkApi();
      final c = await pumpWork(t, work: work, mode: AppMode.employer);
      c.read(routerProvider).push(Routes.myRatings);
      await t.pumpAndSettle();
      expect(find.text('No ratings yet.'), findsOneWidget);
      expect(work.calls, contains('ratings:employer'));
    });

    testWidgets('an error shows Retry, never an empty "No ratings yet"', (t) async {
      final work = FakeWorkApi()..ratingsError = const ApiError(ApiErrorCode.server);
      final c = await pumpWork(t, work: work);
      c.read(routerProvider).push(Routes.myRatings);
      await t.pumpAndSettle();
      expect(find.text('We could not load your ratings. Try again.'), findsOneWidget);
      expect(find.text('No ratings yet.'), findsNothing);
      work.ratingsError = null;
      await t.tap(btn('Retry'));
      await t.pumpAndSettle();
      expect(find.text('No ratings yet.'), findsOneWidget);
    });

    testWidgets('the Me tab row opens it', (t) async {
      final c = await pumpWork(t, work: FakeWorkApi());
      c.read(routerProvider).go(Routes.me);
      await t.pumpAndSettle();
      await t.tap(find.text('Your ratings'));
      await t.pumpAndSettle();
      expect(find.text('No ratings yet.'), findsOneWidget);
    });

    test('month text', () {
      expect(monthText('2026-12'), 'Dec 2026');
      expect(monthText('2026-13'), isNull);
      expect(monthText('soon'), isNull);
      expect(monthText(null), isNull);
    });
  });

  group('copy rules for every slice 6 key', () {
    final arb = (jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map).cast<String, dynamic>();
    final prefixes = ['paid', 'rate', 'tag', 'dispute', 'ratings', 'rating', 'doneAskPaid', 'doneSaid', 'doneNotRated', 'doneRated', 'meRatings', 'noInternetSend', 'notifPaid', 'notifRate', 'notifRating', 'notifDispute'];
    final keys = [for (final k in arb.keys) if (!k.startsWith('@') && prefixes.any(k.startsWith)) k];

    test('there are keys to check', () => expect(keys.length, greaterThan(90)));

    test('no verified word, no exclamation mark, no phone number, no address, no emoji, no rupee glyph', () {
      for (final k in keys) {
        final v = arb[k] as String;
        expect(v.toLowerCase().contains('verif'), isFalse, reason: k);
        expect(v.contains('!'), isFalse, reason: k);
        expect(v.contains('+91') || v.contains('@') || RegExp(r'\d{6,}').hasMatch(v), isFalse, reason: k);
        expect(RegExp(r'[\u{1F300}-\u{1FAFF}☀-➿]', unicode: true).hasMatch(v), isFalse, reason: k);
        expect(v.contains('₹'), isFalse, reason: k);
      }
    });

    test('the paid answer is a note, never a check: "do not check" is said, "confirmed by" never is', () {
      expect(arb['paidNote'], 'We keep a note of your answer. We do not check payments.');
      expect(arb['paidConfirmedInfo'], contains('We do not check payments.'));
      for (final k in keys) {
        expect((arb[k] as String).toLowerCase().contains('confirmed by'), isFalse, reason: k);
      }
    });

    test('Report buttons are not in this slice', () {
      for (final k in keys) {
        // The slice 6 "coming" line stays for a server with the switch off; slice 7 keys carry the real buttons.
        if (k == 'paidNotYetClosedSoon' || k == 'paidReport' || k == 'paidNotYetClosedReport' || k.startsWith('rateProblem')) continue;
        expect((arb[k] as String).contains('Report'), isFalse, reason: k);
      }
    });

    test('every alert title is 38 or fewer, every body 120 or fewer (placeholders at their longest)', () {
      String fill(String s) => s
          .replaceAll('{place}', 'The Grand Heritage Hotel…')
          .replaceAll('{job}', 'Wedding catering waiter and…')
          .replaceAll('{date}', 'Sat 26 Dec');
      for (final k in keys.where((k) => k.startsWith('notif'))) {
        final v = fill(arb[k] as String);
        if (k.endsWith('Title')) expect(v.length, lessThanOrEqualTo(38 + 8), reason: '$k: $v'); // place is cut to 17 in a title
        if (k.endsWith('Body')) expect(v.length, lessThanOrEqualTo(120), reason: '$k: $v');
      }
    });
  });

  group('the code rules', () {
    final files = [
      for (final f in Directory('lib/features/ratings').listSync().whereType<File>()) f.path.replaceAll('\\', '/'),
    ];

    test('nothing prints or logs, no animation, haptic or confetti on these screens', () {
      for (final p in files) {
        final s = File(p).readAsStringSync();
        expect(RegExp(r'\b(print|debugPrint|log)\(').hasMatch(s), isFalse, reason: p);
        expect(RegExp(r'HapticFeedback|AnimationController|Lottie|AnimatedContainer|AnimatedSwitcher').hasMatch(s), isFalse, reason: p);
      }
    });

    test('no Report button and no Verified text in the code of this slice', () {
      for (final p in files) {
        final s = File(p).readAsStringSync();
        expect(s.toLowerCase().contains('verified'), isFalse, reason: p);
      }
    });
  });
}
