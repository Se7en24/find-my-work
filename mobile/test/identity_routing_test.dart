import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/app/session.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fakes.dart';

SessionState signedIn(Me me, {bool under18 = false}) =>
    SessionState(phase: SessionPhase.signedIn, me: me, under18: under18);

void main() {
  setUpAll(loadAnekFont);

  const noDraft = OnboardingDraft();
  final withDob = OnboardingDraft(dateOfBirth: DateTime(1990, 1, 1));
  final withMode = OnboardingDraft(dateOfBirth: DateTime(1990, 1, 1), mode: AppMode.employer);

  group('Routes.sessionRedirect (BACKLOG routing table)', () {
    final cases = <String, (SessionState, OnboardingDraft, String, String?)>{
      'restoring goes to the splash': (const SessionState(phase: SessionPhase.restoring), noDraft, '/jobs', Routes.splash),
      'restoring stays on the splash': (const SessionState(phase: SessionPhase.restoring), noDraft, Routes.splash, null),
      'signed out lands on welcome': (SessionState.signedOut, noDraft, '/jobs', Routes.welcome),
      'signed out may use the phone screen': (SessionState.signedOut, noDraft, Routes.phone, null),
      'signed out may use the code screen': (SessionState.signedOut, noDraft, Routes.code, null),
      'load failure goes to the retry screen': (
        const SessionState(phase: SessionPhase.loadFailed, error: ApiError(ApiErrorCode.network)),
        noDraft,
        '/jobs',
        Routes.loadError,
      ),
      'new user must accept terms first': (
        signedIn(testMe(next: NextStep.acceptTerms, onboarded: false)),
        noDraft,
        Routes.dob,
        Routes.consent,
      ),
      'terms viewer is allowed while consenting': (
        signedIn(testMe(next: NextStep.acceptTerms, onboarded: false)),
        noDraft,
        Routes.legalTerms,
        null,
      ),
      'unfinished onboarding resumes at the date of birth': (
        signedIn(testMe(next: NextStep.completeOnboarding, onboarded: false)),
        noDraft,
        '/jobs',
        Routes.dob,
      ),
      'role needs a date first': (
        signedIn(testMe(next: NextStep.completeOnboarding, onboarded: false)),
        noDraft,
        Routes.role,
        Routes.dob,
      ),
      'profile needs a role first': (
        signedIn(testMe(next: NextStep.completeOnboarding, onboarded: false)),
        withDob,
        Routes.profile,
        Routes.role,
      ),
      'profile is allowed with date and role': (
        signedIn(testMe(next: NextStep.completeOnboarding, onboarded: false)),
        withMode,
        Routes.profile,
        null,
      ),
      'under 18 from the server': (signedIn(testMe(next: NextStep.ageBlocked, onboarded: false)), noDraft, '/jobs', Routes.under18),
      'under 18 decided in this session': (
        signedIn(testMe(next: NextStep.completeOnboarding, onboarded: false), under18: true),
        withDob,
        Routes.role,
        Routes.under18,
      ),
      'blocked account': (signedIn(testMe(next: NextStep.blocked, canUse: false)), noDraft, '/jobs', Routes.blocked),
      'outdated terms for an onboarded user': (
        signedIn(testMe(next: NextStep.acceptTerms)),
        noDraft,
        '/jobs',
        Routes.consent,
      ),
      'onboarded seeker leaves the welcome screen for Jobs': (signedIn(testMe()), noDraft, Routes.welcome, Routes.jobs),
      'onboarded employer leaves sign up for My Posts': (
        signedIn(testMe(mode: AppMode.employer)),
        noDraft,
        Routes.dob,
        Routes.posts,
      ),
      'onboarded user may open the setup screen': (signedIn(testMe()), noDraft, Routes.setupEmployer, null),
      'onboarded user stays on a tab': (signedIn(testMe()), noDraft, Routes.alerts, null),
    };
    cases.forEach((name, c) {
      test(name, () => expect(Routes.sessionRedirect(c.$1, c.$2, c.$3), c.$4));
    });
  });

  group('the app boots to the right screen (S1-06, S1-21, S1-22, S1-23)', () {
    testWidgets('S1-21: a returning seeker goes straight to Jobs, no sign up screens', (t) async {
      await pumpApp(t, backend: FakeBackend(me: testMe()));
      expect(find.text('Work near you. Today.'), findsOneWidget);
      expect(find.text('Before you start'), findsNothing);
    });

    testWidgets('S1-21 / S1-24: a returning employer lands in Hiring (last space held on the account)', (t) async {
      await pumpApp(t, backend: FakeBackend(me: testMe(mode: AppMode.employer)));
      expect(find.text('Hiring'), findsOneWidget);
      expect(find.text('Post'), findsWidgets);
    });

    testWidgets('S1-06: unfinished onboarding resumes at the date of birth', (t) async {
      await pumpApp(t, backend: FakeBackend(me: testMe(next: NextStep.completeOnboarding, onboarded: false)));
      expect(find.text('Your date of birth'), findsOneWidget);
    });

    testWidgets('S1-22: outdated terms show only the consent screen, update variant', (t) async {
      await pumpApp(t, backend: FakeBackend(me: testMe(next: NextStep.acceptTerms)));
      expect(find.text('We updated our terms'), findsOneWidget);
      expect(find.text('Read the new version, then agree to keep using the app.'), findsOneWidget);
    });

    testWidgets('S1-22: agreeing returns to Home', (t) async {
      final fake = FakeBackend(me: testMe(next: NextStep.acceptTerms));
      await pumpApp(t, backend: fake);
      await t.tap(find.text('I accept the Terms of use.'));
      await t.tap(find.text('I agree to the Privacy notice.'));
      await t.pump();
      await t.tap(find.text('Agree and continue'));
      await t.pumpAndSettle();
      expect(find.text('Work near you. Today.'), findsOneWidget);
    });

    testWidgets('S1-23: a blocked account sees a neutral message and no Home', (t) async {
      await pumpApp(t, backend: FakeBackend(me: testMe(next: NextStep.blocked, canUse: false)));
      expect(find.text('This account cannot be used'), findsOneWidget);
      expect(find.text('Work near you. Today.'), findsNothing);
    });

    testWidgets('a saved login that cannot reach the server shows Retry, and Retry recovers', (t) async {
      final fake = FakeBackend(me: testMe())..getMeError = const ApiError(ApiErrorCode.network);
      await pumpApp(t, backend: fake);
      expect(find.text('We could not open your account'), findsOneWidget);
      expect(find.text('No internet. Connect and try again.'), findsOneWidget);
      fake.getMeError = null;
      await t.tap(find.text('Retry'));
      await t.pumpAndSettle();
      expect(find.text('Work near you. Today.'), findsOneWidget);
    });

    testWidgets('a revoked saved login shows the welcome screen with the banner', (t) async {
      final fake = FakeBackend(me: testMe())..getMeError = const ApiError(ApiErrorCode.unauthorized);
      await pumpApp(t, backend: fake);
      expect(find.text('Your login ended. Enter your number to log in again.'), findsOneWidget);
    });

    testWidgets('the session ending while the app is open returns to welcome', (t) async {
      final fake = FakeBackend(me: testMe());
      await pumpApp(t, backend: fake);
      fake.endSession();
      await t.pumpAndSettle();
      expect(find.text('Continue with mobile number'), findsOneWidget);
    });
  });

  group('S1-20 log out', () {
    testWidgets('Log out asks first, then ends the session and shows welcome', (t) async {
      final fake = FakeBackend(me: testMe());
      await pumpApp(t, backend: fake);
      await t.tap(find.text('Me'));
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.text('Log out'), 300); // the Me list gained the Your ratings row
      await t.tap(find.text('Log out'));
      await t.pumpAndSettle();
      expect(find.text('Log out?'), findsOneWidget);
      await t.tap(find.text('Stay logged in'));
      await t.pumpAndSettle();
      expect(find.text('Work near you. Today.'), findsNothing); // on Me, not the feed
      expect(fake.calls, isNot(contains('signOut')));

      await t.tap(find.text('Log out'));
      await t.pumpAndSettle();
      await t.tap(find.text('Log out').last);
      await t.pumpAndSettle();
      expect(fake.calls, contains('signOut'));
      expect(find.text('Continue with mobile number'), findsOneWidget);
    });

    testWidgets('after log out the number is not remembered', (t) async {
      final fake = FakeBackend(me: testMe());
      final c = await pumpApp(t, backend: fake);
      await c.read(sessionProvider.notifier).logout();
      await t.pumpAndSettle();
      expect(c.read(loginFlowProvider).phone10, isNull);
    });
  });
}
