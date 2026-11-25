import 'dart:async';

import 'package:find_my_work/core/crash_reporter.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/employer/employer_jobs_api.dart';
import 'package:find_my_work/data/employer/job_models.dart';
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
  EmployerSummary? employer,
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
      ? (employer ?? const EmployerSummary(businessName: 'Hotel Anand', type: EmployerType.restaurant, areaId: 1, displayLabel: 'Hotel Anand'))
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

/// Fake employer jobs backend for widget tests: records calls, scripted results and errors.
class FakeEmployerJobs implements EmployerJobsApi {
  FakeEmployerJobs({List<MyPost>? posts}) : posts = posts ?? [];

  List<MyPost> posts;
  final List<String> calls = [];
  PostRequest? lastRequest;
  String? lastRequestId;
  final List<String> requestIds = [];

  /// Scripted answers for postJob, consumed in order; an ApiError is thrown.
  final List<Object> postScript = [];
  PostResult defaultResult = const PostResult.posted(jobId: 'job-1', moderation: Moderation.clear, locationExposure: 'approx');
  ApiError? myPostsError;
  ApiError? cancelError;
  ApiError? categoriesError;
  Completer<void>? holdPost;
  Completer<void>? holdList;
  CancelReason? lastCancel;

  @override
  Future<PostResult> postJob(PostRequest request, {required String clientRequestId}) async {
    calls.add('postJob');
    lastRequest = request;
    lastRequestId = clientRequestId;
    requestIds.add(clientRequestId);
    if (holdPost != null) await holdPost!.future;
    if (postScript.isNotEmpty) {
      final next = postScript.removeAt(0);
      if (next is ApiError) throw next;
      return next as PostResult;
    }
    return defaultResult;
  }

  @override
  Future<void> cancelJob(String jobId, CancelReason reason) async {
    calls.add('cancelJob');
    lastCancel = reason;
    if (cancelError != null) throw cancelError!;
    posts = [
      for (final p in posts)
        if (p.id == jobId) p.copyWithStatus(PostStatus.cancelled) else p,
    ];
  }

  @override
  Future<List<MyPost>> myPosts() async {
    calls.add('myPosts');
    if (holdList != null) await holdList!.future;
    if (myPostsError != null) throw myPostsError!;
    return posts;
  }

  @override
  Future<List<PostCategory>> categories() async {
    if (categoriesError != null) throw categoriesError!;
    return [
      for (var i = 0; i < testSlugs.length; i++) PostCategory(slug: testSlugs[i], labelEn: testLabels[i], sortOrder: i),
    ];
  }
}

const List<String> testLabels = [
  'Catering and waiting',
  'Kitchen helper',
  'Workshop assistant',
  'Vehicle workshop helper',
  'Shop assistant',
  'Delivery helper',
  'Event helper',
  'Loading and unloading',
  'Farm and field work',
  'Cleaning helper',
  'Other',
];

/// A post row for tests.
MyPost testPost({
  String id = 'p1',
  String title = 'Waiter / server',
  PostStatus status = PostStatus.live,
  DateTime? start,
  int needed = 2,
  int backups = 0,
  int confirmed = 0,
  bool held = false,
  String siteKind = 'business_premises',
}) {
  final s = start ?? DateTime.utc(2026, 11, 25, 10, 30);
  return MyPost(
    id: id,
    categorySlug: 'catering_waiter',
    title: title,
    description: 'Help serve guests at an event.',
    requirements: 'Neat clothes',
    payType: PayType.perDay,
    amountInr: 800,
    startAt: s,
    endAt: s.add(const Duration(hours: 6)),
    neededCount: needed,
    backupCount: backups,
    confirmedCount: confirmed,
    backupFilled: 0,
    status: status,
    siteKind: siteKind,
    locationExposure: 'approx',
    createdAt: DateTime.utc(2026, 11, 22, 5),
    held: held,
  );
}
