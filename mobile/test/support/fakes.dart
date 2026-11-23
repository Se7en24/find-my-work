import 'dart:async';

import 'package:find_my_work/core/crash_reporter.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/identity/api_error.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:find_my_work/data/identity/repositories.dart';

const String testPhone10 = '9876543210';
const String testName = 'Arun Kumar';

/// A fully onboarded user. [both] sets up both spaces.
Me testMe({
  AppMode mode = AppMode.seeker,
  bool both = true,
  NextStep next = NextStep.home,
  bool onboarded = true,
  bool canUse = true,
}) => Me(
  userId: 'u1',
  nextStep: next,
  canUseApp: canUse,
  displayName: onboarded ? testName : 'New user',
  activeMode: onboarded ? mode : null,
  hasSeeker: onboarded && (both || mode == AppMode.seeker),
  hasEmployer: onboarded && (both || mode == AppMode.employer),
  seeker: onboarded && (both || mode == AppMode.seeker)
      ? const SeekerSummary(skills: ['delivery'], areaId: 1, radiusKm: 10)
      : null,
  employer: onboarded && (both || mode == AppMode.employer)
      ? const EmployerSummary(businessName: 'Hotel Anand', type: EmployerType.restaurant, areaId: 1)
      : null,
  termsToAccept: next == NextStep.acceptTerms ? const TermsToAccept(termsVersion: '0.1', privacyVersion: '0.1') : null,
  termsVersion: '0.1',
  privacyVersion: '0.1',
);

const List<Area> testAreas = [
  Area(id: 1, name: 'Kottayam', centre: GeoPoint(9.5916, 76.5222)),
  Area(id: 2, name: 'Changanassery', centre: GeoPoint(9.4442, 76.5410)),
  Area(id: 3, name: 'Pala', centre: GeoPoint(9.7140, 76.6850)),
];

const List<String> testSlugs = [
  'catering_waiter',
  'kitchen_helper',
  'workshop_assistant',
  'automotive_helper',
  'shop_assistant',
  'delivery',
  'event_staff',
  'loading_unloading',
  'farm_field',
  'cleaning',
  'other',
];

/// One fake for both interfaces: no network in tests. Records every call and
/// lets a test script failures.
class FakeBackend implements AuthRepository, IdentityApi {
  FakeBackend({this.me, bool signedIn = true}) : _signedIn = signedIn && me != null;

  Me? me;
  bool _signedIn;
  final List<String> calls = [];

  // Scripts
  ApiError? requestCodeError;
  final List<ApiError?> verifyScript = [];
  Me? meAfterLogin;
  ApiError? getMeError;
  ApiError? acceptError;
  ApiError? onboardingError;
  WriteResult onboardingResult = WriteResult.ok;
  ApiError? setupError;
  WriteResult setupResult = WriteResult.ok;
  ApiError? areasError;
  ApiError? setModeError;
  OnboardingInput? lastOnboarding;
  SpaceSetupInput? lastSetup;
  String? lastPhone;
  Completer<void>? holdSetup;

  final StreamController<void> _ended = StreamController<void>.broadcast();
  void endSession() {
    _signedIn = false;
    _ended.add(null);
  }

  @override
  bool get hasSession => _signedIn;

  @override
  Stream<void> get sessionEnded => _ended.stream;

  @override
  Future<void> requestCode(String phoneE164) async {
    calls.add('requestCode');
    lastPhone = phoneE164;
    if (requestCodeError != null) throw requestCodeError!;
  }

  @override
  Future<void> verifyCode(String phoneE164, String code) async {
    calls.add('verifyCode');
    lastPhone = phoneE164;
    if (verifyScript.isNotEmpty) {
      final e = verifyScript.removeAt(0);
      if (e != null) throw e;
    }
    _signedIn = true;
    me ??= meAfterLogin ?? testMe(next: NextStep.acceptTerms, onboarded: false);
  }

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    _signedIn = false;
    me = null;
  }

  @override
  Future<Me> getMe() async {
    calls.add('getMe');
    if (getMeError != null) throw getMeError!;
    return me!;
  }

  @override
  Future<PublicConfig> getPublicConfig() async =>
      const PublicConfig(termsVersion: '0.1', privacyVersion: '0.1', bounds: PilotBounds.fallback);

  @override
  Future<void> acceptTerms({required String termsVersion, required String privacyVersion}) async {
    calls.add('acceptTerms');
    if (acceptError != null) throw acceptError!;
    final m = me?.activeMode;
    me = m != null ? testMe(mode: m) : testMe(next: NextStep.completeOnboarding, onboarded: false);
  }

  @override
  Future<WriteResult> completeOnboarding(OnboardingInput input) async {
    calls.add('completeOnboarding');
    lastOnboarding = input;
    if (onboardingError != null) throw onboardingError!;
    if (onboardingResult != WriteResult.ok) return onboardingResult;
    me = testMe(mode: input.mode, both: false);
    return WriteResult.ok;
  }

  @override
  Future<void> setActiveMode(AppMode mode) async {
    calls.add('setActiveMode:${mode.name}');
    if (setModeError != null) throw setModeError!;
    me = me?.copyWith(activeMode: mode);
  }

  @override
  Future<WriteResult> setupSpace(SpaceSetupInput input) async {
    calls.add('setupSpace');
    lastSetup = input;
    if (holdSetup != null) await holdSetup!.future;
    if (setupError != null) throw setupError!;
    if (setupResult != WriteResult.ok) return setupResult;
    me = me?.copyWith(
      activeMode: input.mode,
      hasSeeker: input.mode == AppMode.seeker ? true : null,
      hasEmployer: input.mode == AppMode.employer ? true : null,
    );
    return WriteResult.ok;
  }

  @override
  Future<List<Area>> getAreas() async {
    if (areasError != null) throw areasError!;
    return testAreas;
  }

  @override
  Future<List<String>> getCategorySlugs() async => testSlugs;
}

/// Records every crash report so a test can assert nothing private is in them.
class RecordingReporter implements CrashReporter {
  final List<String> reports = [];

  @override
  void recordError(Object error, StackTrace? stack, {required String source, bool fatal = false}) {
    reports.add('$source|$error');
  }
}
