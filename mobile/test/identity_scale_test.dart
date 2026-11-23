import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';
import 'support/fakes.dart';

Future<void> noOverflow(WidgetTester t, String where) async {
  expect(t.takeException(), isNull, reason: where);
  // scroll the page to the end so every row is laid out
  final scrollables = find.byType(Scrollable);
  if (scrollables.evaluate().isNotEmpty) {
    await t.drag(scrollables.first, const Offset(0, -2000), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull, reason: '$where (scrolled)');
  }
}

/// S1-58 and the UX accessibility list: every new screen reflows at 1.3x and
/// 2.0x text with nothing overflowing.
void main() {
  setUpAll(loadAnekFont);

  for (final scale in [1.3, 2.0]) {
    group('screens at ${scale}x text', () {
      testWidgets('welcome, phone, consent, terms text, date of birth, role, seeker profile', (t) async {
        final fake = FakeBackend(me: null, signedIn: false);
        await pumpApp(t, backend: fake, textScale: scale);
        await noOverflow(t, 'welcome');
        await t.tap(find.text('Continue with mobile number'), warnIfMissed: false);
        await t.pumpAndSettle();
        await noOverflow(t, 'phone');
        await t.enterText(find.byType(TextField), testPhone10);
        await t.pump();
        await t.tap(find.text('Get code'));
        await t.pumpAndSettle();
        await t.enterText(find.byType(TextField), '123456');
        await t.pump(const Duration(milliseconds: 600));
        await t.pumpAndSettle();
        await noOverflow(t, 'consent');
        await t.tap(find.text('Read the Terms of use'));
        await t.pumpAndSettle();
        await noOverflow(t, 'terms text');
        await t.tap(find.bySemanticsLabel('Back'));
        await t.pumpAndSettle();
        await t.tap(find.text('I accept the Terms of use.'));
        await t.tap(find.text('I agree to the Privacy notice.'));
        await t.pump();
        await t.tap(find.text('Agree and continue'));
        await t.pumpAndSettle();
        await noOverflow(t, 'date of birth');
        final fields = find.byType(TextField);
        await t.enterText(fields.at(0), '14');
        await t.enterText(fields.at(1), '03');
        await t.enterText(fields.at(2), '1990');
        await t.pump();
        await t.tap(find.text('Continue'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'confirm sheet');
        await t.tap(find.text('Yes, save it'));
        await t.pumpAndSettle();
        await noOverflow(t, 'role');
        await t.tap(find.text('I want work'));
        await t.pump();
        await t.tap(find.text('Continue'));
        await t.pumpAndSettle();
        await noOverflow(t, 'seeker profile');
        await t.tap(find.text('Choose your area'));
        await t.pumpAndSettle();
        await noOverflow(t, 'area picker');
      });

      testWidgets('employer profile, pin picker, under 18, blocked, retry, consent declined', (t) async {
        final fake = FakeBackend(me: testMe(next: NextStep.completeOnboarding, onboarded: false));
        await pumpApp(t, backend: fake, textScale: scale);
        final fields = find.byType(TextField);
        await t.enterText(fields.at(0), '14');
        await t.enterText(fields.at(1), '03');
        await t.enterText(fields.at(2), '1990');
        await t.pump();
        await t.tap(find.text('Continue'));
        await t.pumpAndSettle();
        await t.tap(find.text('Yes, save it'));
        await t.pumpAndSettle();
        await t.tap(find.text("I'm hiring"));
        await t.pump();
        await t.tap(find.text('Continue'));
        await t.pumpAndSettle();
        await noOverflow(t, 'employer profile');
        await t.tap(find.text('Shop'));
        await t.pump();
        await noOverflow(t, 'employer profile with notes');
        await t.tap(find.text('Set the pin'));
        await t.pumpAndSettle();
        await noOverflow(t, 'pin picker');
      });

      testWidgets('under 18, blocked, load retry and the declined state', (t) async {
        await pumpApp(t, backend: FakeBackend(me: testMe(next: NextStep.ageBlocked, onboarded: false)), textScale: scale);
        await noOverflow(t, 'under 18');
        await pumpApp(t, backend: FakeBackend(me: testMe(next: NextStep.blocked, canUse: false)), textScale: scale);
        await noOverflow(t, 'blocked');
        await pumpApp(
          t,
          backend: FakeBackend(me: testMe())..getMeError = const ApiError(ApiErrorCode.network),
          textScale: scale,
        );
        await noOverflow(t, 'load retry');
        await pumpApp(t, backend: FakeBackend(me: testMe(next: NextStep.acceptTerms, onboarded: false)), textScale: scale);
        await t.tap(find.text('Not now'));
        await t.pumpAndSettle();
        await noOverflow(t, 'declined');
      });

      testWidgets('Me tab with the switch card, the setup sheet and the logout dialog', (t) async {
        await pumpApp(t, backend: FakeBackend(me: testMe(both: false)), textScale: scale);
        await t.tap(find.bySemanticsLabel(RegExp('^Me')).last);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'me');
        await t.tap(find.text('Set up hiring'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'setup sheet');
        await t.tap(find.text('Not now'));
        await t.pumpAndSettle();
        await noOverflow(t, 'me scrolled');
        await t.tap(find.text('Log out'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: 'logout dialog');
        expect(find.text('Stay logged in'), findsOneWidget);
      });

      testWidgets('employer Me tab', (t) async {
        await pumpApp(t, backend: FakeBackend(me: testMe(mode: AppMode.employer)), textScale: scale);
        await t.tap(find.bySemanticsLabel(RegExp('^Me')).last);
        await t.pumpAndSettle();
        await noOverflow(t, 'employer me');
      });
    });
  }
}
