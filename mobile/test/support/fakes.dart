import 'dart:async';

import 'package:find_my_work/core/crash_reporter.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/employer/employer_jobs_api.dart';
import 'package:find_my_work/data/employer/job_models.dart';
import 'package:find_my_work/data/feed/feed_api.dart';
import 'package:find_my_work/data/feed/feed_cache.dart';
import 'package:find_my_work/data/feed/feed_models.dart';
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
  String accountStatus = 'active',
}) => Me(
  userId: 'u1',
  accountStatus: accountStatus,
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
      ? (employer ??
            const EmployerSummary(
              businessName: 'Hotel Anand',
              type: EmployerType.restaurant,
              areaId: 1,
              displayLabel: 'Hotel Anand',
            ))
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
  String? ownPhone = '+919876543210';

  // The approval gate (D30)
  HiringDetails hiringDetails = const HiringDetails(
    current: HiringValues(
      businessName: 'Hotel Anand',
      type: EmployerType.restaurant,
      addressText: 'Main Road, near the bus stand',
      point: GeoPoint(9.5916, 76.5222),
      areaId: 1,
    ),
  );
  ApiError? detailsError;
  ApiError? updateError;
  ApiError? reviewError;
  ApiError? withdrawChangeError;
  HiringSaveResult saveResult = const HiringSaveResult(state: ApprovalState.approved);
  HiringUpdate? lastUpdate;

  @override
  Future<HiringDetails> getMyHiringDetails() async {
    calls.add('getMyHiringDetails');
    if (detailsError != null) throw detailsError!;
    return hiringDetails;
  }

  @override
  Future<HiringSaveResult> updateHiringDetails(HiringUpdate update) async {
    calls.add('updateHiringDetails');
    lastUpdate = update;
    if (updateError != null) throw updateError!;
    return saveResult;
  }

  @override
  Future<void> requestEmployerReview() async {
    calls.add('requestEmployerReview');
    if (reviewError != null) throw reviewError!;
  }

  @override
  Future<void> withdrawEmployerChange() async {
    calls.add('withdrawEmployerChange');
    if (withdrawChangeError != null) throw withdrawChangeError!;
  }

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
  Future<PublicConfig> getPublicConfig() async => PublicConfig(
    termsVersion: '0.1',
    privacyVersion: '0.1',
    bounds: PilotBounds.fallback,
    approval: approvalConfig,
    reportsOn: safetyOn,
    blocksOn: safetyOn,
    safetyHelp: safetyHelp,
  );

  /// `safety_help` of the public config (the help line numbers and whether the founder checked them).
  SafetyHelp safetyHelp = const SafetyHelp(
    verified: true,
    lines: [
      HelpLine(code: 'emergency', number: '112'),
      HelpLine(code: 'women', number: '181'),
      HelpLine(code: 'child', number: '1098'),
      HelpLine(code: 'cyber', number: '1930'),
    ],
  );

  ApprovalConfig approvalConfig = const ApprovalConfig();

  /// `features.reports` and `features.blocks` of the public config.
  bool safetyOn = false;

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
  PostResult defaultResult = const PostResult.posted(
    jobId: 'job-1',
    moderation: Moderation.clear,
    locationExposure: 'approx',
  );
  ApiError? myPostsError;
  ApiError? categoriesError;
  Completer<void>? holdPost;
  Completer<void>? holdList;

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
  int backupFilled = 0,
  DateTime? completedAt,
  bool autoClosed = false,
  double lengthHours = 6,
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
    endAt: s.add(Duration(minutes: (lengthHours * 60).round())),
    neededCount: needed,
    backupCount: backups,
    confirmedCount: confirmed,
    backupFilled: backupFilled,
    status: status,
    siteKind: siteKind,
    locationExposure: 'approx',
    createdAt: DateTime.utc(2026, 11, 22, 5),
    held: held,
    completedAt: completedAt,
    autoClosed: autoClosed,
  );
}

// ---------------------------------------------------------------------------
// Slice 3: the worker feed
// ---------------------------------------------------------------------------

/// "Now" for the feed tests: 11:30 on 22 Nov 2026 in Kottayam (IST), written
/// as an instant so the tests do not depend on the machine's time zone.
final DateTime feedNow = DateTime.utc(2026, 11, 22, 6, 0);

/// An instant [hours] after [feedNow].
DateTime feedAt(num hours) => feedNow.add(Duration(minutes: (hours * 60).round()));

String _istDay(DateTime t) {
  final d = t.toUtc().add(const Duration(hours: 5, minutes: 30));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

/// One feed row. By default an exact business job 5 hours from [feedNow].
FeedJob testFeedJob({
  String id = 'job-1',
  String title = 'Workshop helper',
  String slug = 'workshop_assistant',
  PayType payType = PayType.perDay,
  int pay = 800,
  double startHours = 5,
  double lengthHours = 6,
  ListingState state = ListingState.open,
  int spots = 2,
  int backups = 0,
  PlaceExposure exposure = PlaceExposure.exact,
  int? distanceM = 1200,
  int? bandLo = 0,
  int? bandHi = 2,
  String? area = 'Thirunakkara',
  String label = 'Raju Motors',
  double? rating,
  int ratingCount = 0,
  int rescueRank = 1,
  int sortDist = 1200,
  String? blockedReason,
}) {
  final start = feedAt(startHours);
  return FeedJob(
    id: id,
    title: title,
    categorySlug: slug,
    payType: payType,
    payInr: pay,
    startAt: start,
    endAt: start.add(Duration(minutes: (lengthHours * 60).round())),
    blockedReason: blockedReason,
    listingState: state,
    spotsLeft: spots,
    backupSpotsLeft: backups,
    exposure: exposure,
    publicRadiusM: exposure == PlaceExposure.approx ? 750 : 0,
    distanceM: exposure == PlaceExposure.exact ? distanceM : null,
    bandLoKm: bandLo,
    bandHiKm: bandHi,
    areaId: 1,
    areaName: area,
    employerLabel: label,
    rating: rating,
    ratingCount: ratingCount,
    istDay: _istDay(start),
    rescueRank: rescueRank,
    sortDistM: sortDist,
  );
}

/// `n` distinct rows in the order given.
List<FeedJob> testFeedJobs(int n, {int firstIndex = 1}) => [
  for (var i = 0; i < n; i++)
    testFeedJob(
      id: 'job-${firstIndex + i}',
      title: 'Job ${firstIndex + i}',
      startHours: 5.0 + (firstIndex + i),
      sortDist: 1000 + (firstIndex + i) * 100,
    ),
];

/// A detail row for [job] (the 28 keys of `get_job`, parsed).
JobDetail testDetail(
  FeedJob job, {
  String description = 'Help at the counter.',
  String requirements = 'Neat clothes, Experience',
  int needed = 3,
  int backupCount = 0,
  double? lat = 9.59,
  double? lng = 76.52,
  String? businessType = 'workshop',
}) => JobDetail(
  job: job,
  description: description,
  requirements: requirements,
  neededCount: needed,
  backupCount: backupCount,
  lat: lat,
  lng: lng,
  businessType: businessType,
);

/// Fake feed backend: records every query (so a test can prove what was sent)
/// and lets a test script answers, failures and delays.
class FakeFeedApi implements FeedApi {
  FakeFeedApi({List<FeedJob>? jobs, List<FeedJob>? far}) : jobs = jobs ?? [], farJobs = far ?? [];

  /// In range, in the server order (the fake never re-sorts).
  List<FeedJob> jobs;

  /// Returned for the "Farther away" call (`beyondM` set).
  List<FeedJob> farJobs;
  final List<FeedQuery> queries = [];
  final List<String> calls = [];
  final Map<String, JobDetail> details = {};
  final List<Object> script = [];
  ApiError? farError;
  ApiError? detailError;
  ApiError? categoriesError;
  ApiError? setAreaError;
  Completer<void>? hold;
  Completer<void>? holdDetail;
  FakeBackend? backend;
  int? lastArea;
  List<FeedCategory>? categoryList;

  int get farCalls => queries.where((q) => q.beyondM != null).length;

  @override
  Future<List<FeedJob>> nearbyJobs(FeedQuery query) async {
    queries.add(query);
    calls.add(query.beyondM != null ? 'far' : (query.cursor != null ? 'page' : 'first'));
    if (hold != null) await hold!.future;
    if (query.beyondM != null && farError != null) throw farError!;
    if (script.isNotEmpty) {
      final next = script.removeAt(0);
      if (next is ApiError) throw next;
      return (next as List).cast<FeedJob>();
    }
    if (query.beyondM != null) return farJobs.take(query.limit).toList();
    var start = 0;
    final c = query.cursor;
    if (c != null) {
      final at = jobs.indexWhere((j) => j.id == c.id);
      start = at < 0 ? 0 : at + 1;
    }
    return jobs.skip(start).take(query.limit).toList();
  }

  @override
  Future<JobDetail> getJob(String jobId, {required int areaId}) async {
    calls.add('detail');
    if (holdDetail != null) await holdDetail!.future;
    if (detailError != null) throw detailError!;
    final d = details[jobId];
    if (d == null) throw const ApiError(ApiErrorCode.jobNotFound);
    return d;
  }

  @override
  Future<void> setSeekerArea(int areaId) async {
    calls.add('setArea');
    if (setAreaError != null) throw setAreaError!;
    lastArea = areaId;
    backend?.me = backend!.me?.copyWith(seekerAreaId: areaId);
  }

  @override
  Future<List<FeedCategory>> categories() async {
    calls.add('categories');
    if (categoriesError != null) throw categoriesError!;
    return categoryList ??
        [for (var i = 0; i < testSlugs.length; i++) FeedCategory(slug: testSlugs[i], labelEn: testLabels[i])];
  }
}

/// In-memory feed cache with the same keep-and-forget rules as the file one.
class MemoryFeedCache implements FeedCache {
  final Map<String, CachedFeed> entries = {};
  String? user;
  int clears = 0;

  @override
  Future<CachedFeed?> read({required String userId, required String key}) async => user == userId ? entries[key] : null;

  @override
  Future<void> write({required String userId, required String key, required CachedFeed page}) async {
    if (user != userId) entries.clear();
    user = userId;
    entries[key] = page;
  }

  @override
  Future<void> clear() async {
    clears++;
    entries.clear();
    user = null;
  }
}
