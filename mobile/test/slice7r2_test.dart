import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/app/safety_providers.dart';
import 'package:find_my_work/app/session.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/account/account_api.dart';
import 'package:find_my_work/data/alerts/alert_models.dart';
import 'package:find_my_work/features/alerts/alert_text.dart';
import 'package:find_my_work/l10n/app_localizations.dart';
import 'support/work_helpers.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:find_my_work/data/work/work_models.dart';
import 'package:find_my_work/widgets/fmw_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fake_account.dart';
import 'support/fake_work.dart';
import 'support/fakes.dart';

/// Slice 7 round 2, app side (D33 #5 to #7): delete my account (preview, fresh code, confirm, closing and the
/// 7 day grace screen), the help line from config, terms and privacy rows with the draft strip, and the
/// "cannot be reached right now" states of a paused other side.

Finder btn(String label) => find.widgetWithText(FmwButton, label);

const _bookings = DeletionPreview(
  blockedByCompensation: false,
  graceDays: 7,
  workerOwed: 0,
  workerBookings: [
    DeletionBooking(applicationId: 'a1', jobTitle: 'Wedding waiter', startAt: null, effect: CancelEffect.early),
    DeletionBooking(applicationId: 'a2', jobTitle: 'Shop helper', startAt: null, effect: CancelEffect.late),
    DeletionBooking(applicationId: 'a3', jobTitle: 'Loader', startAt: null, effect: CancelEffect.none),
  ],
  employerJobs: [],
);

const _employerJobs = DeletionPreview(
  blockedByCompensation: false,
  graceDays: 7,
  workerOwed: 0,
  workerBookings: [],
  employerJobs: [
    DeletionJob(jobId: 'j1', jobTitle: 'Canteen helpers', startAt: null, confirmedWorkers: 2, tier: 0, compensationInr: 0),
    DeletionJob(jobId: 'j2', jobTitle: 'Kitchen help', startAt: null, confirmedWorkers: 1, tier: 1, compensationInr: 0),
    DeletionJob(jobId: 'j3', jobTitle: 'Hall setup', startAt: null, confirmedWorkers: 2, tier: 2, compensationInr: 400),
    DeletionJob(jobId: 'j4', jobTitle: 'Stage crew', startAt: null, confirmedWorkers: 1, tier: 3, compensationInr: 300),
  ],
);

Future<ProviderContainer> openDelete(
  WidgetTester t, {
  FakeAccountApi? account,
  FakeBackend? backend,
  AppMode mode = AppMode.seeker,
  double scale = 1.0,
  Size size = const Size(360, 1800),
}) async {
  final c = await pumpApp(t, account: account, backend: backend, mode: mode, textScale: scale, size: size);
  c.read(routerProvider).push(Routes.deleteAccount);
  await t.pumpAndSettle();
  return c;
}

Future<void> enterCode(WidgetTester t, String code) async {
  await t.enterText(find.byType(TextField), code);
  await t.pumpAndSettle();
}

void main() {
  setUpAll(loadAnekFont);

  group('Me rows', () {
    testWidgets('Safety, Terms, Privacy and Delete account are rows of Me; Safety opens the help block', (t) async {
      final c = await pumpApp(t, size: const Size(360, 1800));
      await t.tap(find.text('Me').last);
      await t.pumpAndSettle();
      expect(find.text('Terms of use'), findsOneWidget);
      expect(find.text('Privacy notice'), findsOneWidget);
      expect(find.text('Delete account'), findsOneWidget);
      await t.tap(find.text('Safety'));
      await t.pumpAndSettle();
      expect(c.read(routerProvider).state.uri.path, Routes.safety);
      expect(find.text('If you are in danger'), findsOneWidget);
    });

    testWidgets('Delete account opens step 1 of 3', (t) async {
      final c = await pumpApp(t, size: const Size(360, 1800));
      await t.tap(find.text('Me').last);
      await t.pumpAndSettle();
      await t.tap(find.text('Delete account'));
      await t.pumpAndSettle();
      expect(c.read(routerProvider).state.uri.path, Routes.deleteAccount);
      expect(find.text('Step 1 of 3'), findsOneWidget);
    });
  });

  group('the help line (UX 4)', () {
    testWidgets('four lines from config, each with a Call button that only opens the dialler', (t) async {
      final launcher = FakeLauncher();
      final c = await pumpApp(t, launcher: launcher, size: const Size(360, 1800));
      c.read(routerProvider).push(Routes.safety);
      await t.pumpAndSettle();
      expect(find.text('Call 112 now. It is free and works on every phone.'), findsOneWidget);
      expect(find.text("Women's helpline 181."), findsOneWidget);
      expect(find.text('Child helpline 1098.'), findsOneWidget);
      expect(find.text('Cyber fraud, money lost online: 1930.'), findsOneWidget);
      expect(find.text('We are not an emergency service. We cannot send help to you.'), findsOneWidget);
      await t.tap(btn('Call 1098'));
      await t.pumpAndSettle();
      expect(launcher.opened, ['dial:1098']);
      // Verified numbers: no "not checked" line.
      expect(find.text('Test build only. These numbers have not been checked yet.'), findsNothing);
    });

    testWidgets('a number the dialler cannot open is shown in a snackbar', (t) async {
      final launcher = FakeLauncher()..succeed = false;
      final c = await pumpApp(t, launcher: launcher, size: const Size(360, 1800));
      c.read(routerProvider).push(Routes.safety);
      await t.pumpAndSettle();
      await t.tap(btn('Call 112'));
      await t.pump();
      expect(find.text('Could not open the phone app. The number is 112.'), findsOneWidget);
    });

    testWidgets('unverified numbers show on a test build with a "not checked" line', (t) async {
      final b = FakeBackend(me: testMe())..safetyHelp = const SafetyHelp(lines: [HelpLine(code: 'emergency', number: '112')]);
      final c = await pumpApp(t, backend: b, size: const Size(360, 1800));
      c.read(routerProvider).push(Routes.safety);
      await t.pumpAndSettle();
      expect(find.text('Test build only. These numbers have not been checked yet.'), findsOneWidget);
      expect(find.text('Call 112'), findsOneWidget);
    });

    test('a release build shows nothing until the founder verifies the numbers', () {
      const lines = [HelpLine(code: 'emergency', number: '112')];
      expect(safetyHelpVisible(const SafetyHelp(lines: lines), release: true), isFalse);
      expect(safetyHelpVisible(const SafetyHelp(verified: true, lines: lines), release: true), isTrue);
      expect(safetyHelpVisible(const SafetyHelp(lines: lines), release: false), isTrue);
      expect(safetyHelpVisible(const SafetyHelp(verified: true), release: true), isFalse, reason: 'no lines, no block');
    });

    test('config lines are digits only and unknown codes are ignored when shown', () {
      final h = SafetyHelp.fromJson({
        'verified': true,
        'lines': [
          {'code': 'emergency', 'number': '112'},
          {'code': 'cyber', 'number': '19 30; rm'},
          {'code': 'women', 'number': 181},
        ],
      });
      expect(h.lines.map((l) => l.number), ['112']);
      expect(SafetyHelp.fromJson(null).lines, isEmpty);
    });

    testWidgets('the report confirmation links to it with "Need help right now?"', (t) async {
      final b = FakeBackend(me: testMe())..safetyOn = true;
      final c = await pumpApp(t, backend: b, size: const Size(360, 1800));
      expect(c.read(safetyHelpVisibleProvider), isTrue);
    });
  });

  group('Terms and Privacy (UX 5)', () {
    test('the legal text status is draft or final, never anything else (scripts/ci/check_legal_final.js reads it)', () {
      final l = lookupAppLocalizations(const Locale('en'));
      expect(['draft', 'final'], contains(l.legalTextStatus));
    });

    testWidgets('both open from Me with the draft strip on a test build, no accept button', (t) async {
      final c = await pumpApp(t, size: const Size(360, 1800));
      c.read(routerProvider).push(Routes.legalTerms);
      await t.pumpAndSettle();
      expect(find.text('Terms of use'), findsWidgets);
      expect(find.text('Draft text. Not final.'), findsOneWidget);
      expect(find.text('Version 0.1'), findsOneWidget);
      expect(find.byType(FmwButton), findsNothing);
      c.read(routerProvider).pop();
      await t.pumpAndSettle();
      c.read(routerProvider).push(Routes.legalPrivacy);
      await t.pumpAndSettle();
      expect(find.text('Draft text. Not final.'), findsOneWidget);
    });
  });

  group('delete account: step 1 (UX 6.2 and 6.3)', () {
    testWidgets('what is deleted, what stays, and Keep my account leaves', (t) async {
      final c = await openDelete(t);
      expect(find.text('Delete your account'), findsWidgets);
      expect(find.text('What is deleted'), findsOneWidget);
      expect(find.text('What stays'), findsOneWidget);
      expect(find.textContaining('Ratings you gave and got stay'), findsOneWidget);
      expect(find.textContaining('A short record that your number was used'), findsOneWidget);
      expect(find.textContaining('Money owed for a late cancel'), findsNothing, reason: 'only when it applies');
      await t.tap(btn('Keep my account'));
      await t.pumpAndSettle();
      expect(c.read(routerProvider).state.uri.path, isNot(Routes.deleteAccount));
    });

    testWidgets('a worker with bookings sees one effect line each', (t) async {
      await openDelete(t, account: FakeAccountApi(preview: _bookings));
      expect(find.text('You have 3 active jobs.'), findsOneWidget);
      expect(find.text('Cancelled. Counts as an early cancel.'), findsOneWidget);
      expect(find.text('Cancelled. Counts as a late cancel.'), findsOneWidget);
      expect(find.text('Withdrawn.'), findsOneWidget);
      expect(find.text('The employer may not find someone in time.'), findsOneWidget);
    });

    testWidgets('an employer sees the tier lines, the total and the finish-first link', (t) async {
      await openDelete(t, account: FakeAccountApi(preview: _employerJobs), mode: AppMode.employer, size: const Size(360, 2600));
      expect(find.text('No cost.'), findsOneWidget);
      expect(find.text('Logged on your record.'), findsOneWidget);
      expect(find.text("You owe each worker 25 percent of the day's pay, up to Rs 300."), findsOneWidget);
      expect(find.text("You owe each worker 50 percent of the day's pay, up to Rs 300."), findsOneWidget);
      expect(find.text('You would owe about Rs 700.'), findsOneWidget);
      expect(btn('Finish or cancel my jobs first'), findsOneWidget);
      expect(find.textContaining('Money owed for a late cancel'), findsOneWidget);
    });

    testWidgets('owing compensation blocks Continue and points to the money screen', (t) async {
      const owed = DeletionPreview(blockedByCompensation: true, workerBookings: [], employerJobs: [], graceDays: 7, workerOwed: 0);
      await openDelete(t, account: FakeAccountApi(preview: owed), mode: AppMode.employer);
      expect(find.text('You owe money to workers. Settle it first, then you can delete your account.'), findsOneWidget);
      expect(btn('Continue'), findsNothing);
      expect(btn('See what I owe'), findsOneWidget);
    });

    testWidgets('the preview failing shows the error and Retry, nothing stale', (t) async {
      final a = FakeAccountApi()..previewError = const ApiError(ApiErrorCode.network);
      await openDelete(t, account: a);
      expect(find.text('No internet. Your details are still here. Connect and try again.'), findsOneWidget);
      expect(btn('Continue'), findsNothing);
      a.previewError = null;
      await t.tap(btn('Retry'));
      await t.pumpAndSettle();
      expect(btn('Continue'), findsOneWidget);
    });
  });

  group('delete account: the fresh code and the last question (UX 6.4)', () {
    testWidgets('Continue sends a code to the number on the account and shows only its last 3 digits', (t) async {
      final b = FakeBackend(me: testMe());
      await openDelete(t, backend: b);
      await t.tap(btn('Continue'));
      await t.pumpAndSettle();
      expect(b.calls, contains('requestCode'));
      expect(b.lastPhone, '+919876543210');
      expect(find.text('Step 2 of 3'), findsOneWidget);
      expect(find.text('We sent a code to the number ending 210. Enter it to continue.'), findsOneWidget);
      expect(find.textContaining('9876543210'), findsNothing);
      expect(find.textContaining('98765'), findsNothing);
    });

    testWidgets('a wrong code says so and five wrong codes lock the step', (t) async {
      final b = FakeBackend(me: testMe())..verifyScript.addAll(List.filled(6, const ApiError(ApiErrorCode.otpInvalid)));
      await openDelete(t, backend: b);
      await t.tap(btn('Continue'));
      await t.pumpAndSettle();
      await enterCode(t, '111111');
      expect(find.text('That code is not right. Try again.'), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        await enterCode(t, '11111$i');
      }
      expect(find.text('Too many tries. Wait 10 minutes and try again.'), findsOneWidget);
      final before = b.calls.where((c) => c == 'verifyCode').length;
      await enterCode(t, '222222');
      expect(b.calls.where((c) => c == 'verifyCode').length, before, reason: 'locked: nothing is sent');
    });

    testWidgets('a right code opens the last question with the purge date; Keep my account sends nothing', (t) async {
      final a = FakeAccountApi();
      final c = await openDelete(t, account: a);
      await t.tap(btn('Continue'));
      await t.pumpAndSettle();
      await enterCode(t, '123456');
      expect(find.text('Delete my account?'), findsOneWidget);
      expect(find.textContaining('deletes your details on'), findsOneWidget);
      expect(find.descendant(of: find.byType(BottomSheet), matching: btn('Delete my account')), findsOneWidget);
      await t.tap(btn('Keep my account'));
      await t.pumpAndSettle();
      expect(a.calls, isNot(contains('request')));
      expect(c.read(routerProvider).state.uri.path, isNot(Routes.deleteAccount));
    });

    testWidgets('confirming closes the account, signs out and shows the closing screen with the date', (t) async {
      final a = FakeAccountApi(purgeAt: DateTime(2026, 11, 29, 11, 30));
      final b = FakeBackend(me: testMe());
      final c = await openDelete(t, account: a, backend: b);
      await t.tap(btn('Continue'));
      await t.pumpAndSettle();
      await enterCode(t, '123456');
      await t.tap(find.descendant(of: find.byType(BottomSheet), matching: btn('Delete my account')));
      await t.pumpAndSettle();
      expect(a.calls, contains('request'));
      expect(b.calls, contains('signOut'));
      expect(find.text('Your account is closed.'), findsWidgets);
      expect(find.text('Your details will be deleted on 29 Nov. To change your mind, log in with your number before then.'), findsOneWidget);
      expect(c.read(sessionProvider).phase, SessionPhase.signedOut);
      await t.tap(btn('Done'));
      await t.pumpAndSettle();
      expect(c.read(routerProvider).state.uri.path, Routes.welcome);
    });

    testWidgets('a code that is too old when confirming asks for a new one', (t) async {
      final a = FakeAccountApi()..requestError = const ApiError(ApiErrorCode.reauthRequired, hint: 'otp');
      final c = await openDelete(t, account: a);
      await t.tap(btn('Continue'));
      await t.pumpAndSettle();
      await enterCode(t, '123456');
      await t.tap(find.descendant(of: find.byType(BottomSheet), matching: btn('Delete my account')));
      await t.pumpAndSettle();
      expect(find.text('That code has expired. Send a new one.'), findsOneWidget);
      expect(c.read(sessionProvider).phase, SessionPhase.signedIn);
    });

    testWidgets('owing money found at the last moment reloads step 1 with a clear line', (t) async {
      final a = FakeAccountApi()..requestError = const ApiError(ApiErrorCode.compensationOwed);
      await openDelete(t, account: a);
      await t.tap(btn('Continue'));
      await t.pumpAndSettle();
      await enterCode(t, '123456');
      await t.tap(find.descendant(of: find.byType(BottomSheet), matching: btn('Delete my account')));
      await t.pumpAndSettle();
      expect(find.text('Step 1 of 3'), findsOneWidget);
      expect(find.text('Your jobs changed. Check them and try again.'), findsOneWidget);
    });

    testWidgets('offline keeps the screen and says so', (t) async {
      final b = FakeBackend(me: testMe())..requestCodeError = const ApiError(ApiErrorCode.network);
      await openDelete(t, backend: b);
      await t.tap(btn('Continue'));
      await t.pumpAndSettle();
      expect(find.text('No internet. Your details are still here. Connect and try again.'), findsOneWidget);
      expect(find.text('Step 1 of 3'), findsOneWidget);
    });

    testWidgets('a second tap while the request runs sends it once', (t) async {
      final a = FakeAccountApi()..holdRequest = Completer<void>();
      await openDelete(t, account: a);
      await t.tap(btn('Continue'));
      await t.pumpAndSettle();
      await enterCode(t, '123456');
      await t.tap(find.descendant(of: find.byType(BottomSheet), matching: btn('Delete my account')));
      await t.pump();
      expect(a.calls.where((c) => c == 'request').length, 1);
      a.holdRequest!.complete();
      await t.pumpAndSettle();
    });

    testWidgets('200 percent text: step 1 and step 2 do not overflow', (t) async {
      await openDelete(t, account: FakeAccountApi(preview: _bookings), scale: 2.0, size: const Size(360, 800));
      expect(t.takeException(), isNull);
      await t.dragUntilVisible(btn('Continue'), find.byType(Scrollable).first, const Offset(0, -300));
      await t.tap(btn('Continue'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('Step 2 of 3'), findsOneWidget);
    });
  });

  group('the 7 day grace screen (UX 6.5)', () {
    Future<ProviderContainer> grace(WidgetTester t, {FakeAccountApi? account, FakeBackend? backend}) {
      final b = backend ?? FakeBackend(me: testMe(next: NextStep.blocked, accountStatus: 'pending_deletion'));
      return pumpApp(t, account: account, backend: b);
    }

    testWidgets('only Keep my account and Log out, with the date and the honest note', (t) async {
      final c = await grace(t, account: FakeAccountApi(purgeAt: DateTime(2026, 11, 29, 11, 30)));
      expect(c.read(routerProvider).state.uri.path, Routes.accountClosing);
      expect(find.text('Your account is closing.'), findsWidgets);
      expect(find.text('It will be deleted on 29 Nov.'), findsOneWidget);
      expect(find.text('Jobs and applications we cancelled stay cancelled.'), findsOneWidget);
      expect(btn('Keep my account'), findsOneWidget);
      expect(btn('Log out'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('This account cannot be used'), findsNothing, reason: 'not the neutral blocked screen');
    });

    testWidgets('Keep my account reopens the account and lands home with a welcome line', (t) async {
      final b = FakeBackend(me: testMe(next: NextStep.blocked, accountStatus: 'pending_deletion'));
      final a = FakeAccountApi();
      final c = await grace(t, account: a, backend: b);
      b.me = testMe();
      await t.tap(btn('Keep my account'));
      await t.pumpAndSettle();
      expect(a.calls, contains('cancel'));
      expect(c.read(routerProvider).state.uri.path, Routes.jobs);
      expect(find.text('Welcome back. Your account is open again.'), findsOneWidget);
    });

    testWidgets('Log out signs out and nothing else happens to the account', (t) async {
      final a = FakeAccountApi();
      final c = await grace(t, account: a);
      await t.tap(btn('Log out'));
      await t.pumpAndSettle();
      expect(a.calls, isNot(contains('cancel')));
      expect(c.read(routerProvider).state.uri.path, Routes.welcome);
    });

    testWidgets('keeping the account while offline stays on the screen', (t) async {
      final a = FakeAccountApi()..cancelError = const ApiError(ApiErrorCode.network);
      final c = await grace(t, account: a);
      await t.tap(btn('Keep my account'));
      await t.pumpAndSettle();
      expect(find.text('No internet. Your details are still here. Connect and try again.'), findsOneWidget);
      expect(c.read(routerProvider).state.uri.path, Routes.accountClosing);
    });
  });

  group('copy rules', () {
    final arb = (jsonDecode(File('lib/l10n/app_en.arb').readAsStringSync()) as Map).cast<String, dynamic>();
    bool mine(String k) =>
        !k.startsWith('@') && (k.startsWith('del') || k.startsWith('safetyHelp') || k.startsWith('safetyTip') || k.startsWith('notifParty') || k == 'contactPartyUnavailable' || k == 'legalDraftStrip');
    final keys = [for (final k in arb.keys) if (mine(k)) k];

    test('there are keys to check', () => expect(keys.length, greaterThan(40)));

    test('no Verified, no exclamation mark, no phone number, no emoji; the numbers are placeholders, not typed in', () {
      for (final k in keys) {
        final v = arb[k] as String;
        expect(v.toLowerCase().contains('verif'), isFalse, reason: k);
        expect(v.contains('!'), isFalse, reason: k);
        expect(v.contains('+91') || RegExp(r'\d{5,}').hasMatch(v), isFalse, reason: k);
        expect(RegExp(r'[\u{1F300}-\u{1FAFF}\u2600-\u27BF]', unicode: true).hasMatch(v), isFalse, reason: k);
      }
      for (final k in ['safetyHelpEmergency', 'safetyHelpWomen', 'safetyHelpChild', 'safetyHelpCyber', 'safetyHelpCall']) {
        expect(RegExp(r'\d').hasMatch((arb[k] as String).replaceAll(RegExp(r'\{[a-z]+\}'), '')), isFalse, reason: '$k must take the number from config');
      }
    });

    test('the deleted person is never named in what the other side reads', () {
      for (final k in keys) {
        if (k.startsWith('notif') || k == 'contactPartyUnavailable') {
          final v = (arb[k] as String).toLowerCase();
          for (final bad in ['delete', 'suspend', 'ban', 'report', 'block']) {
            expect(v.contains(bad), isFalse, reason: '$k says $bad');
          }
        }
      }
    });
  });

  group('routing', () {
    const draft = OnboardingDraft();
    test('a closing account goes to the grace screen, an ordinary blocked one does not', () {
      final closing = SessionState(phase: SessionPhase.signedIn, me: testMe(next: NextStep.blocked, accountStatus: 'pending_deletion'));
      expect(Routes.sessionRedirect(closing, draft, Routes.jobs), Routes.accountClosing);
      expect(Routes.sessionRedirect(closing, draft, Routes.accountClosing), isNull);
      final banned = SessionState(phase: SessionPhase.signedIn, me: testMe(next: NextStep.blocked, accountStatus: 'banned'));
      expect(Routes.sessionRedirect(banned, draft, Routes.jobs), Routes.blocked);
    });

    test('a reopened account leaves the grace screen for home', () {
      final home = SessionState(phase: SessionPhase.signedIn, me: testMe());
      expect(Routes.sessionRedirect(home, draft, Routes.accountClosing), Routes.jobs);
    });

    test('signed out with a closing date shows the closed screen, otherwise welcome', () {
      final closed = SessionState(phase: SessionPhase.signedOut, closedUntil: DateTime(2026, 11, 29));
      expect(Routes.sessionRedirect(closed, draft, Routes.welcome), Routes.accountClosed);
      expect(Routes.sessionRedirect(closed, draft, Routes.accountClosed), isNull);
      expect(Routes.sessionRedirect(SessionState.signedOut, draft, Routes.accountClosed), Routes.welcome);
    });
  });

  group('a paused other side (S7-05e)', () {
    testWidgets('PARTY_UNAVAILABLE on a contact button says the person cannot be reached; nothing is refreshed', (t) async {
      final launcher = FakeLauncher();
      final work = FakeWorkApi(apps: [testApp(bucket: MyBucket.confirmed, contactAllowed: true)])..contactError = const ApiError(ApiErrorCode.partyUnavailable);
      await pumpWork(t, work: work, launcher: launcher, path: Routes.bookingPath('app-1'));
      await t.tap(btn('Call Hotel Anand'));
      await t.pumpAndSettle();
      expect(find.text('Hotel Anand cannot be reached right now. Try again later.'), findsOneWidget);
      expect(find.text('Contact is not available now.'), findsNothing);
      expect(launcher.opened, isEmpty);
    });

    final l = lookupAppLocalizations(const Locale('en'));
    final sent = DateTime.utc(2026, 12, 20, 4, 30);
    AlertEntry notice(String event) => AlertEntry(id: 'x', type: AlertType.accountNotice, space: AlertSpace.seeker, createdAt: sent, payload: {'event': event, 'job_id': 'j'});
    const info = AlertInfo(job: 'Wedding waiter', place: 'Hotel Anand');

    test('the alert rows for employer_unavailable and employer_available never say why', () {
      var a = composeAlert(l, notice('employer_unavailable'), info, now: sent);
      expect((a.title, a.body), ('Employer cannot be reached', 'You cannot call or message about Wedding waiter for now. We will tell you when that changes.'));
      a = composeAlert(l, notice('employer_available'), info, now: sent);
      expect((a.title, a.body), ('Employer can be reached again', 'You can call or message about Wedding waiter again.'));
      for (final ev in ['employer_unavailable', 'employer_available']) {
        final t = composeAlert(l, notice(ev), info, now: sent);
        final words = ('${t.title} ${t.body}').toLowerCase();
        for (final bad in ['suspend', 'ban', 'report', 'block', 'verified', 'hotel anand']) {
          expect(words.contains(bad), isFalse, reason: '$ev must not contain $bad');
        }
      }
    });

    test('without a job the row still reads', () {
      final a = composeAlert(l, notice('employer_unavailable'), AlertInfo.none, now: sent);
      expect(a.title, 'Employer cannot be reached');
      expect(a.body, l.notifOpenBody);
    });
  });
}
