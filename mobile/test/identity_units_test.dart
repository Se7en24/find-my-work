import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/core/safe_report.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:find_my_work/data/identity/supabase_backend.dart';
import 'package:find_my_work/features/auth/error_text.dart';
import 'package:find_my_work/features/auth/phone_rules.dart';
import 'package:find_my_work/features/onboarding/dob_rules.dart';
import 'package:find_my_work/features/profile/profile_rules.dart';
import 'package:find_my_work/l10n/app_localizations_en.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'helpers.dart';
import 'support/fakes.dart';

void main() {
  setUpAll(loadAnekFont);

  group('phone rules (S1-02)', () {
    test('normalising a paste', () {
      expect(normalisePhone('+91 98765 43210'), '9876543210');
      expect(normalisePhone('098765 43210'), '9876543210');
      expect(normalisePhone('9876543210'), '9876543210');
      expect(normalisePhone('abc'), '');
    });
    test('checks', () {
      expect(checkPhone(''), PhoneCheck.incomplete);
      expect(checkPhone('98765'), PhoneCheck.incomplete);
      expect(checkPhone('5876543210'), PhoneCheck.badStart);
      expect(checkPhone('0'), PhoneCheck.badStart);
      expect(checkPhone('98765432101'), PhoneCheck.tooLong);
      expect(checkPhone('9876543210'), PhoneCheck.ok);
      expect(checkPhone('6000000000'), PhoneCheck.ok);
    });
  });

  group('date of birth rules (S1-07)', () {
    final today = DateTime(2026, 11, 22);
    test('validation table', () {
      expect(checkDob('', '03', '1990', today), DobCheck.incomplete);
      expect(checkDob('14', '03', '199', today), DobCheck.incomplete);
      expect(checkDob('31', '02', '1990', today), DobCheck.notADate);
      expect(checkDob('00', '03', '1990', today), DobCheck.notADate);
      expect(checkDob('14', '13', '1990', today), DobCheck.notADate);
      expect(checkDob('29', '02', '2023', today), DobCheck.notADate);
      expect(checkDob('29', '02', '2024', today), DobCheck.ok);
      expect(checkDob('23', '11', '2026', today), DobCheck.future);
      expect(checkDob('14', '03', '1900', today), DobCheck.tooOld);
      expect(checkDob('14', '03', '1990', today), DobCheck.ok);
    });
    test('the 18th birthday is the boundary (same rule as the server)', () {
      final t = DateTime.utc(2026, 11, 22);
      expect(isAdult(DateTime(2008, 11, 22), t), isTrue);
      expect(isAdult(DateTime(2008, 11, 23), t), isFalse);
      expect(isAdult(DateTime(2010, 1, 1), t), isFalse);
      // 29 February: the cutoff of 29 Feb 2044 is 28 Feb 2026
      expect(isAdult(DateTime(2026 - 18, 2, 28), DateTime.utc(2026, 2, 28)), isTrue);
    });
  });

  group('profile rules', () {
    test('person names', () {
      expect(checkPersonName(''), NameCheck.empty);
      expect(checkPersonName('A'), NameCheck.empty);
      expect(checkPersonName('Arun Kumar'), NameCheck.ok);
      expect(checkPersonName("Mary-Ann D'Souza."), NameCheck.ok);
      expect(checkPersonName('Arun 5'), NameCheck.chars);
      expect(checkPersonName('Arun@'), NameCheck.chars);
      expect(checkPersonName('a' * 41), NameCheck.tooLong);
      expect(checkPersonName('അരുണ്'), NameCheck.ok); // Malayalam letters
    });
    test('business names allow digits and ampersand', () {
      expect(checkBusinessName('Hotel 5 & Co.'), NameCheck.ok);
      expect(checkBusinessName('x' * 61), NameCheck.tooLong);
    });
    test('masked name', () {
      expect(maskedName('Arun Kumar'), 'Arun K.');
      expect(maskedName('  Arun   Kumar Nair '), 'Arun N.');
      expect(maskedName('Arun'), 'Arun');
      expect(maskedName(''), '');
    });
    test('nearest area', () {
      expect(nearestArea(testAreas, const GeoPoint(9.70, 76.69))?.name, 'Pala');
      expect(nearestArea(const [], const GeoPoint(9.7, 76.6)), isNull);
    });
  });

  group('time text', () {
    final l = AppLocalizationsEn();
    test('rounds up and switches units', () {
      expect(timeLeftText(l, const Duration(seconds: 42)), '0:42');
      expect(timeLeftText(l, const Duration(milliseconds: 41200)), '0:42');
      expect(timeLeftText(l, const Duration(seconds: 60)), '1:00');
      expect(timeLeftText(l, const Duration(minutes: 15)), '15 minutes');
      expect(timeLeftText(l, const Duration(minutes: 150)), '3 hours');
      expect(timeLeftText(l, Duration.zero), '0:00');
    });
  });

  group('API errors map to typed values (SLICE0_LOG table)', () {
    test('server codes', () {
      for (final (message, code) in [
        ('NEEDS_SETUP', ApiErrorCode.needsSetup),
        ('ONBOARDING_REQUIRED', ApiErrorCode.onboardingRequired),
        ('CONSENT_OUTDATED', ApiErrorCode.consentOutdated),
        ('CONSENT_REQUIRED', ApiErrorCode.consentRequired),
        ('ACCOUNT_INACTIVE', ApiErrorCode.accountInactive),
        ('RATE_LIMITED', ApiErrorCode.rateLimited),
        ('VERSION_MISMATCH', ApiErrorCode.versionMismatch),
        ('AGE_DECLARATION_REQUIRED', ApiErrorCode.ageDeclarationRequired),
        ('ALREADY_ONBOARDED', ApiErrorCode.alreadyOnboarded),
        ('ALREADY_SET_UP', ApiErrorCode.alreadySetUp),
        ('UNKNOWN_FIELD', ApiErrorCode.unknownField),
        ('INVALID_NAME', ApiErrorCode.invalidName),
        ('INVALID_BUSINESS_TYPE', ApiErrorCode.invalidBusinessType),
        ('INVALID_LOCATION', ApiErrorCode.invalidLocation),
        ('OUTSIDE_PILOT_AREA', ApiErrorCode.outsidePilotArea),
        ('INVALID_AREA', ApiErrorCode.invalidArea),
        ('INVALID_SKILLS', ApiErrorCode.invalidSkills),
        ('INVALID_RADIUS', ApiErrorCode.invalidRadius),
        ('INVALID_BIO', ApiErrorCode.invalidBio),
        ('INVALID_ADDRESS', ApiErrorCode.invalidAddress),
        ('SOMETHING_NEW', ApiErrorCode.unknown),
      ]) {
        expect(ApiErrorCode.fromServer(message), code, reason: message);
      }
    });

    test('PostgREST errors keep the hint, 401 is unauthorized, 22P02 is a bad mode', () {
      final needs = mapSupabaseError(
        const sb.PostgrestException(message: 'NEEDS_SETUP', code: 'PT412', hint: 'employer'),
      );
      expect(needs.code, ApiErrorCode.needsSetup);
      expect(needs.hint, 'employer');
      expect(mapSupabaseError(const sb.PostgrestException(message: 'x', code: '42501')).code, ApiErrorCode.unauthorized);
      expect(mapSupabaseError(const sb.PostgrestException(message: 'JWT', code: 'PGRST301')).code, ApiErrorCode.unauthorized);
      expect(mapSupabaseError(const sb.PostgrestException(message: 'x', code: '22P02')).code, ApiErrorCode.invalidMode);
      expect(mapSupabaseError(const sb.PostgrestException(message: 'weird', code: 'XX000')).code, ApiErrorCode.server);
    });

    test('GoTrue errors', () {
      expect(
        mapSupabaseError(
          const sb.AuthApiException('For security purposes, you can only request this after 42 seconds.', statusCode: '429', code: 'over_sms_send_rate_limit'),
        ),
        isA<ApiError>()
            .having((e) => e.code, 'code', ApiErrorCode.otpRateLimited)
            .having((e) => e.retryAfter, 'retryAfter', const Duration(seconds: 42)),
      );
      expect(
        mapSupabaseError(const sb.AuthApiException('Token has expired or is invalid', statusCode: '403', code: 'otp_expired'), duringLogin: true).code,
        ApiErrorCode.otpInvalid,
      );
      expect(mapSupabaseError(const sb.AuthApiException('x', statusCode: '500', code: 'sms_send_failed')).code, ApiErrorCode.otpSmsFailed);
      expect(mapSupabaseError(sb.AuthRetryableFetchException(message: 'offline')).code, ApiErrorCode.network);
      expect(mapSupabaseError(Exception('boom')).code, ApiErrorCode.unknown);
    });

    test('copy for each situation comes from the copy table', () {
      final l = AppLocalizationsEn();
      expect(errorMessage(l, const ApiError(ApiErrorCode.network)), l.commonNoInternetKept);
      expect(errorMessage(l, const ApiError(ApiErrorCode.network), context: ErrorContext.code), l.otpOffline);
      expect(errorMessage(l, const ApiError(ApiErrorCode.server), context: ErrorContext.code), l.otpServerError);
      expect(errorMessage(l, const ApiError(ApiErrorCode.accountInactive)), 'This account cannot be used.');
      expect(errorMessage(l, const ApiError(ApiErrorCode.unknown)), l.commonServerError);
    });
  });

  test('a geography point arrives as EWKB hex and is read as latitude and longitude', () {
    final p = pointFromEwkbForTest('0101000020E6100000287E8CB96B21534090A0F831E62E2340');
    expect(p!.lat, closeTo(9.5916, 0.0001));
    expect(p.lng, closeTo(76.5222, 0.0001));
    expect(pointFromEwkbForTest(null), isNull);
    expect(pointFromEwkbForTest('zz'), isNull);
  });

  test('Me.fromJson reads the get_me shape', () {
    final me = Me.fromJson({
      'ok': true,
      'user_id': 'u',
      'account_status': 'active',
      'can_use_app': true,
      'next_step': 'home',
      'onboarded': true,
      'display_name': 'Anu New',
      'active_mode': 'employer',
      'spaces': {'seeker': true, 'employer': true},
      'seeker': {'skills': ['delivery'], 'languages': [], 'bio': null, 'area_id': 1, 'radius_km': 15},
      'employer': {'business_name': 'Hotel', 'business_type': 'restaurant', 'area_id': 2},
      'terms_to_accept': null,
      'terms_version': '0.1',
      'privacy_version': '0.1',
    });
    expect(me.nextStep, NextStep.home);
    expect(me.activeMode, AppMode.employer);
    expect(me.hasSeeker && me.hasEmployer, isTrue);
    expect(me.seeker!.radiusKm, 15);
    expect(me.employer!.type, EmployerType.restaurant);
    expect(NextStep.parse('age_blocked'), NextStep.ageBlocked);
    expect(NextStep.parse('something_new'), NextStep.blocked, reason: 'an unknown step must never open the app');
  });

  group('S1-57 crash reports carry no phone number or name', () {
    test('reportCaught keeps only the error code and the type', () {
      final r = RecordingReporter();
      reportCaught(r, const ApiError(ApiErrorCode.server, hint: 'seeker'), null, source: 'test');
      reportCaught(r, Exception('call to +919876543210 for Arun Kumar failed'), null, source: 'test');
      reportCaught(r, StateError('Arun Kumar 9876543210'), null, source: 'test');
      expect(r.reports, hasLength(3));
      for (final s in r.reports) {
        expect(s, isNot(contains('9876543210')));
        expect(s, isNot(contains('Arun')));
      }
      expect(r.reports.first, contains('ApiError(server:seeker)'));
      expect(r.reports[1], contains('SanitizedError(_Exception)'));
    });

    testWidgets('a failed sign-up in the app reports without the number or the name', (t) async {
      final r = RecordingReporter();
      final fake = FakeBackend(me: null, signedIn: false)
        ..requestCodeError = const ApiError(ApiErrorCode.server);
      await pumpApp(t, backend: fake, reporter: r);
      await t.tap(find.text('Continue with mobile number'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), testPhone10);
      await t.pump();
      await t.tap(find.text('Get code'));
      await t.pumpAndSettle();
      expect(r.reports, isNotEmpty);
      for (final s in r.reports) {
        expect(s, isNot(contains(testPhone10)));
        expect(s, isNot(contains('+91')));
      }
    });

    testWidgets('a failed profile save reports without the name', (t) async {
      final r = RecordingReporter();
      final fake = FakeBackend(me: testMe(both: false))..setupError = const ApiError(ApiErrorCode.server);
      await pumpApp(t, backend: fake, reporter: r);
      await t.tap(find.text('Me'));
      await t.pumpAndSettle();
      await t.tap(find.text('Set up hiring'));
      await t.pumpAndSettle();
      await t.tap(find.text('Start setup'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).first, 'Secret Name Hotel');
      await t.enterText(find.byType(TextField).last, 'Secret Road, Thirunakkara');
      await t.ensureVisible(find.text('Shop'));
      await t.tap(find.text('Shop'));
      await t.ensureVisible(find.text('Set the pin'));
      await t.tap(find.text('Set the pin'));
      await t.pumpAndSettle();
      await t.tap(find.text('Confirm location'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Save and switch'));
      await t.tap(find.text('Save and switch'));
      await t.pumpAndSettle();
      expect(r.reports, isNotEmpty);
      for (final s in r.reports) {
        expect(s, isNot(contains('Secret')));
      }
    });
  });

  testWidgets('S1-55: there is no language picker anywhere in the identity screens', (t) async {
    await pumpApp(t, backend: FakeBackend(me: testMe()));
    await t.tap(find.text('Me'));
    await t.pumpAndSettle();
    expect(find.textContaining('Language'), findsNothing);
    expect(find.byType(DropdownButton), findsNothing);
  });
}
