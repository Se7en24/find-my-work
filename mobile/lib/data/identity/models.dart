import 'package:flutter/foundation.dart';

import '../../core/mode.dart';
import '../feed/feed_models.dart';

/// Where the server says the app must go next (get_me.next_step).
enum NextStep {
  blocked,
  ageBlocked,
  acceptTerms,
  completeOnboarding,
  home;

  static NextStep parse(String? s) => switch (s) {
    'blocked' => NextStep.blocked,
    'age_blocked' => NextStep.ageBlocked,
    'accept_terms' => NextStep.acceptTerms,
    'complete_onboarding' => NextStep.completeOnboarding,
    'home' => NextStep.home,
    // An unknown step must never open the app: treat it as blocked.
    _ => NextStep.blocked,
  };
}

extension AppModeWire on AppMode {
  String get wire => this == AppMode.seeker ? 'seeker' : 'employer';
  AppMode get other => this == AppMode.seeker ? AppMode.employer : AppMode.seeker;
  static AppMode? parse(String? s) => switch (s) {
    'seeker' => AppMode.seeker,
    'employer' => AppMode.employer,
    _ => null,
  };
}

/// Business types the server accepts (write_employer_profile).
enum EmployerType {
  restaurant('restaurant'),
  caterer('caterer'),
  workshop('workshop'),
  shop('shop'),
  farm('farm'),
  eventOrg('event_org'),
  household('household'),
  other('other');

  const EmployerType(this.wire);
  final String wire;

  static EmployerType? parse(String? s) {
    for (final t in values) {
      if (t.wire == s) return t;
    }
    return null;
  }
}

@immutable
class SeekerSummary {
  const SeekerSummary({required this.skills, required this.areaId, required this.radiusKm});
  final List<String> skills;
  final int? areaId;
  final int radiusKm;
}

@immutable
class EmployerSummary {
  const EmployerSummary({
    required this.businessName,
    required this.type,
    required this.areaId,
    this.displayLabel = '',
    this.verificationLevel = 'unverified',
    this.locationExposure = 'approx',
    this.tier = 'new',
    this.minLeadMinutes = 120,
    this.maxHorizonDays = 60,
    this.postsPerDay = 2,
    this.postsLeftToday,
    this.maxSlots = 5,
    this.maxHours = 24,
    this.nextPostReviewed = true,
    this.owedTotalInr = 0,
    this.owedCount = 0,
    this.postingBlocked = false,
    this.cancelsLate = false,
    this.approval,
  });

  final String businessName;
  final EmployerType? type;
  final int? areaId;

  /// What workers see instead of the name (a household shows as "Home in <area>").
  final String displayLabel;
  final String verificationLevel;

  /// `exact` or `approx`: how the saved place is published today.
  final String locationExposure;

  /// `new`, `established` or `verified` (get_me.employer.tier). Until the
  /// server says otherwise the app uses the strict new-employer rules.
  final String tier;
  final int minLeadMinutes;
  final int maxHorizonDays;
  final int postsPerDay;
  final int? postsLeftToday;

  /// Needed plus Backups may not pass this (5 for a new employer, 100 otherwise).
  final int maxSlots;

  /// Longest job in hours for a new employer; null for everyone else.
  final int? maxHours;

  /// True while the next post will be held for review.
  final bool nextPostReviewed;

  /// Money owed to workers for late cancels (get_me, slice 5a). Posting is paused while it is open.
  final int owedTotalInr;
  final int owedCount;
  final bool postingBlocked;

  /// The "Cancels late" band word. Never a count.
  final bool cancelsLate;

  /// The approval gate (D30). Null when the server sent no block.
  final EmployerApproval? approval;

  bool get isNewEmployer => tier == 'new';
  bool get isHousehold => type == EmployerType.household;
}

@immutable
class TermsToAccept {
  const TermsToAccept({required this.termsVersion, required this.privacyVersion});
  final String termsVersion;
  final String privacyVersion;
}

/// The signed-in user as the server sees it (get_me). Holds no phone number:
/// the phone only lives in the auth session.
@immutable
class Me {
  const Me({
    required this.userId,
    required this.nextStep,
    required this.canUseApp,
    required this.displayName,
    required this.activeMode,
    required this.hasSeeker,
    required this.hasEmployer,
    this.seeker,
    this.employer,
    this.termsToAccept,
    this.termsVersion = '',
    this.privacyVersion = '',
    this.accountStatus = 'active',
  });

  final String userId;

  /// `account_status` of get_me. `pending_deletion` is the 7 day grace period (the only state with a screen of its own).
  final String accountStatus;
  bool get isClosing => accountStatus == 'pending_deletion';
  final NextStep nextStep;
  final bool canUseApp;
  final String displayName;

  /// Null until onboarding is complete.
  final AppMode? activeMode;
  final bool hasSeeker;
  final bool hasEmployer;
  final SeekerSummary? seeker;
  final EmployerSummary? employer;
  final TermsToAccept? termsToAccept;
  final String termsVersion;
  final String privacyVersion;

  bool hasSpace(AppMode m) => m == AppMode.seeker ? hasSeeker : hasEmployer;

  Me copyWith({AppMode? activeMode, bool? hasSeeker, bool? hasEmployer, int? seekerAreaId}) => Me(
    userId: userId,
    nextStep: nextStep,
    canUseApp: canUseApp,
    displayName: displayName,
    activeMode: activeMode ?? this.activeMode,
    hasSeeker: hasSeeker ?? this.hasSeeker,
    hasEmployer: hasEmployer ?? this.hasEmployer,
    seeker: seekerAreaId == null || seeker == null
        ? seeker
        : SeekerSummary(skills: seeker!.skills, areaId: seekerAreaId, radiusKm: seeker!.radiusKm),
    employer: employer,
    termsToAccept: termsToAccept,
    termsVersion: termsVersion,
    privacyVersion: privacyVersion,
    accountStatus: accountStatus,
  );

  factory Me.fromJson(Map<String, dynamic> j) {
    final spaces = (j['spaces'] as Map?)?.cast<String, dynamic>() ?? const {};
    final s = (j['seeker'] as Map?)?.cast<String, dynamic>();
    final e = (j['employer'] as Map?)?.cast<String, dynamic>();
    final t = (j['terms_to_accept'] as Map?)?.cast<String, dynamic>();
    return Me(
      userId: j['user_id'] as String? ?? '',
      accountStatus: j['account_status'] as String? ?? 'active',
      nextStep: NextStep.parse(j['next_step'] as String?),
      canUseApp: j['can_use_app'] as bool? ?? false,
      displayName: j['display_name'] as String? ?? '',
      activeMode: AppModeWire.parse(j['active_mode'] as String?),
      hasSeeker: spaces['seeker'] == true,
      hasEmployer: spaces['employer'] == true,
      seeker: s == null
          ? null
          : SeekerSummary(
              skills: ((s['skills'] as List?) ?? const []).whereType<String>().toList(),
              areaId: (s['area_id'] as num?)?.toInt(),
              radiusKm: (s['radius_km'] as num?)?.toInt() ?? 10,
            ),
      employer: e == null
          ? null
          : EmployerSummary(
              businessName: e['business_name'] as String? ?? '',
              type: EmployerType.parse(e['business_type'] as String?),
              areaId: (e['area_id'] as num?)?.toInt(),
              displayLabel: e['display_label'] as String? ?? '',
              verificationLevel: e['verification_level'] as String? ?? 'unverified',
              locationExposure: e['location_exposure'] as String? ?? 'approx',
              tier: e['tier'] as String? ?? 'new',
              minLeadMinutes: (e['min_lead_minutes'] as num?)?.toInt() ?? 120,
              maxHorizonDays: (e['max_horizon_days'] as num?)?.toInt() ?? 60,
              postsPerDay: (e['posts_per_day'] as num?)?.toInt() ?? 2,
              postsLeftToday: (e['posts_left_today'] as num?)?.toInt(),
              maxSlots: (e['max_slots'] as num?)?.toInt() ?? 5,
              maxHours: e.containsKey('max_hours') ? (e['max_hours'] as num?)?.toInt() : 24,
              nextPostReviewed: e['next_post_reviewed'] as bool? ?? true,
              owedTotalInr: (e['owed_total_inr'] as num?)?.toInt() ?? 0,
              owedCount: (e['owed_count'] as num?)?.toInt() ?? 0,
              postingBlocked: e['posting_blocked'] == true,
              cancelsLate: e['cancels_late'] == true,
              approval: EmployerApproval.fromJson(e['approval']),
            ),
      termsToAccept: t == null
          ? null
          : TermsToAccept(
              termsVersion: t['terms_version'] as String? ?? '',
              privacyVersion: t['privacy_version'] as String? ?? '',
            ),
      termsVersion: j['terms_version'] as String? ?? '',
      privacyVersion: j['privacy_version'] as String? ?? '',
    );
  }
}

/// A point on the map as latitude and longitude (kept free of map packages so
/// the data layer does not depend on them).
@immutable
class GeoPoint {
  const GeoPoint(this.lat, this.lng);
  final double lat;
  final double lng;

  @override
  bool operator ==(Object other) => other is GeoPoint && other.lat == lat && other.lng == lng;

  @override
  int get hashCode => Object.hash(lat, lng);
}

/// Pilot bounding box from get_public_config.location.pilot_bbox
/// ([south, west, north, east]).
@immutable
class PilotBounds {
  const PilotBounds({required this.south, required this.west, required this.north, required this.east});

  /// Used until the server value is known (the pilot district).
  static const PilotBounds fallback = PilotBounds(south: 9.30, west: 76.30, north: 9.95, east: 76.95);

  final double south;
  final double west;
  final double north;
  final double east;

  bool contains(GeoPoint p) => p.lat >= south && p.lat <= north && p.lng >= west && p.lng <= east;

  GeoPoint get centre => GeoPoint((south + north) / 2, (west + east) / 2);

  factory PilotBounds.fromJson(List<dynamic>? l) {
    if (l == null || l.length < 4) return fallback;
    final v = l.map((e) => (e as num).toDouble()).toList();
    return PilotBounds(south: v[0], west: v[1], north: v[2], east: v[3]);
  }
}

/// Pay thresholds from get_public_config.limits.pay. Warnings only; the
/// server refuses an amount above [hardMax].
@immutable
class PayRules {
  const PayRules({
    this.hardMax = 50000,
    this.perDayLow = 400,
    this.perDayHigh = 2000,
    this.perHourLow = 60,
    this.perHourHigh = 400,
  });

  final int hardMax;
  final int perDayLow;
  final int perDayHigh;
  final int perHourLow;
  final int perHourHigh;

  factory PayRules.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const PayRules();
    int v(String k, int d) => (j[k] as num?)?.toInt() ?? d;
    return PayRules(
      hardMax: v('hard_max_inr', 50000),
      perDayLow: v('per_day_low', 400),
      perDayHigh: v('per_day_high', 2000),
      perHourLow: v('per_hour_low', 60),
      perHourHigh: v('per_hour_high', 400),
    );
  }
}

@immutable
class PublicConfig {
  const PublicConfig({
    required this.termsVersion,
    required this.privacyVersion,
    required this.bounds,
    this.pay = const PayRules(),
    this.feed = const FeedConfig(),
    this.pollSeconds = 60,
    this.approval = const ApprovalConfig(),
    this.reportsOn = false,
    this.blocksOn = false,
    this.safetyHelp = const SafetyHelp(),
    this.cancelCapInr = 300,
  });

  /// `limits.cancel_tiers.cap_inr`: the most one worker is owed for a late cancel (the same number the cancel flow uses).
  final int cancelCapInr;

  /// `safety_help`: the four help line numbers and whether the founder has checked them.
  final SafetyHelp safetyHelp;

  /// `features.reports` and `features.blocks` (slice 7): the Report and Block menus show only when the server says so.
  final bool reportsOn;
  final bool blocksOn;
  final String termsVersion;
  final String privacyVersion;
  final PilotBounds bounds;
  final PayRules pay;

  /// Feed rules (page size, thin supply, distance and pay options).
  final FeedConfig feed;

  /// How often the S4 screens refresh while visible (`limits.apply.poll_seconds`).
  final int pollSeconds;

  /// The employer approval gate and the team's number (D30).
  final ApprovalConfig approval;

  factory PublicConfig.fromJson(Map<String, dynamic> j) {
    final v = (j['versions'] as Map?)?.cast<String, dynamic>() ?? const {};
    final loc = (j['location'] as Map?)?.cast<String, dynamic>() ?? const {};
    final limits = (j['limits'] as Map?)?.cast<String, dynamic>() ?? const {};
    return PublicConfig(
      pay: PayRules.fromJson((limits['pay'] as Map?)?.cast<String, dynamic>()),
      feed: FeedConfig.fromJson((limits['feed'] as Map?)?.cast<String, dynamic>()),
      pollSeconds: ((limits['apply'] as Map?)?['poll_seconds'] as num?)?.toInt() ?? 60,
      termsVersion: v['terms_version'] as String? ?? '',
      privacyVersion: v['privacy_version'] as String? ?? '',
      bounds: PilotBounds.fromJson(loc['pilot_bbox'] as List?),
      approval: ApprovalConfig.fromJson(j['approval']),
      reportsOn: (j['features'] as Map?)?['reports'] == true,
      blocksOn: (j['features'] as Map?)?['blocks'] == true,
      safetyHelp: SafetyHelp.fromJson(j['safety_help']),
      cancelCapInr: (((limits['cancel_tiers'] as Map?)?['cap_inr']) as num?)?.toInt() ?? 300,
    );
  }
}

/// One help line of `get_public_config().safety_help`. [code] is `emergency`, `women`, `child` or `cyber`.
@immutable
class HelpLine {
  const HelpLine({required this.code, required this.number});
  final String code;
  final String number;
}

/// The help line numbers. They come from config so they can change without a release. [verified] is false until the
/// founder has checked every number (D33 #7); a release build shows nothing while it is false.
@immutable
class SafetyHelp {
  const SafetyHelp({this.verified = false, this.lines = const []});
  final bool verified;
  final List<HelpLine> lines;

  factory SafetyHelp.fromJson(Object? raw) {
    if (raw is! Map) return const SafetyHelp();
    final lines = <HelpLine>[];
    for (final r in (raw['lines'] as List? ?? const [])) {
      if (r is! Map) continue;
      final code = r['code'];
      final number = r['number'];
      // Digits only: the number is typed into the dialler, so nothing else may get through.
      if (code is String && number is String && RegExp(r'^[0-9]{3,5}$').hasMatch(number)) {
        lines.add(HelpLine(code: code, number: number));
      }
    }
    return SafetyHelp(verified: raw['verified'] == true, lines: lines);
  }
}

/// A seeded area (public.areas).
@immutable
class Area {
  const Area({required this.id, required this.name, required this.centre});
  final int id;
  final String name;
  final GeoPoint centre;
}

/// What the app sends to complete_onboarding. The server creates only the
/// home space, so the whole draft is submitted once at the end.
@immutable
class OnboardingInput {
  const OnboardingInput({
    required this.mode,
    required this.displayName,
    required this.dateOfBirth,
    this.areaId,
    this.point,
    this.skills,
    this.radiusKm,
    this.businessName,
    this.businessType,
    this.addressText,
  });

  final AppMode mode;
  final String displayName;
  final DateTime dateOfBirth;
  final int? areaId;

  /// Seeker: the area centre (coarse). Employer: the pin.
  final GeoPoint? point;
  final List<String>? skills;
  final int? radiusKm;
  final String? businessName;
  final EmployerType? businessType;
  final String? addressText;
}

/// Details for the one-time setup of the second space (setup_space).
@immutable
class SpaceSetupInput {
  const SpaceSetupInput.seeker({required List<String> this.skills, required int this.radiusKm, this.areaId, this.point})
    : mode = AppMode.seeker,
      businessName = null,
      businessType = null,
      addressText = null;

  const SpaceSetupInput.employer({
    required String this.businessName,
    required EmployerType this.businessType,
    required GeoPoint this.point,
    this.addressText,
    this.areaId,
  }) : mode = AppMode.employer,
       skills = null,
       radiusKm = null;

  final AppMode mode;
  final List<String>? skills;
  final int? radiusKm;
  final int? areaId;
  final GeoPoint? point;
  final String? businessName;
  final EmployerType? businessType;
  final String? addressText;
}

/// Result of a write that can come back as HTTP 200 `{ok:false, code}`.
enum WriteResult { ok, textRejected, ageNotEligible }

// ---------------------------------------------------------------------------
// Employer approval before posting (D30)
// ---------------------------------------------------------------------------

/// The server's approval states. Approval is permission to post, not a badge:
/// nothing a worker sees changes with it.
enum ApprovalState {
  waiting('waiting'),
  approved('approved'),
  rejected('rejected'),
  recheck('recheck'),
  recheckRejected('recheck_rejected');

  const ApprovalState(this.wire);
  final String wire;

  static ApprovalState? parse(Object? s) {
    for (final v in values) {
      if (v.wire == s) return v;
    }
    return null;
  }
}

/// `get_me.employer.approval`. The app never works any of this out.
@immutable
class EmployerApproval {
  const EmployerApproval({
    required this.state,
    this.required = true,
    this.reasonCode,
    this.canResubmit = false,
    this.canPost = false,
    this.hiringPaused = false,
    this.submittedAt,
    this.dueAt,
    this.callAttempts = 0,
    this.lastCallAttemptAt,
  });

  /// The gate is switched on.
  final bool required;
  final ApprovalState state;
  final String? reasonCode;
  final bool canResubmit;

  /// Ignores money owed (that is `posting_blocked`).
  final bool canPost;
  final bool hiringPaused;
  final DateTime? submittedAt;
  final DateTime? dueAt;
  final int callAttempts;
  final DateTime? lastCallAttemptAt;

  static EmployerApproval? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final state = ApprovalState.parse(raw['state']);
    if (state == null) return null;
    DateTime? time(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;
    return EmployerApproval(
      required: raw['required'] == true,
      state: state,
      reasonCode: raw['reason_code'] as String?,
      canResubmit: raw['can_resubmit'] == true,
      canPost: raw['can_post'] == true,
      hiringPaused: raw['hiring_paused'] == true,
      submittedAt: time(raw['submitted_at']),
      dueAt: time(raw['due_at']),
      callAttempts: (raw['call_attempts'] as num?)?.toInt() ?? 0,
      lastCallAttemptAt: time(raw['last_call_attempt_at']),
    );
  }
}

/// `get_public_config.approval`: the team's hours and number. Without a number
/// every "Call us" stays hidden.
@immutable
class ApprovalConfig {
  const ApprovalConfig({this.required = false, this.teamPhone, this.open = '09:00', this.close = '18:00', this.days = const [1, 2, 3, 4, 5, 6]});

  final bool required;
  final String? teamPhone;
  final String open;
  final String close;

  /// ISO weekdays, 1 = Monday.
  final List<int> days;

  static ApprovalConfig fromJson(Object? raw) {
    if (raw is! Map) return const ApprovalConfig();
    final phone = raw['team_phone'];
    final days = [if (raw['days'] is List) for (final d in raw['days'] as List) if (d is num && d >= 1 && d <= 7) d.toInt()];
    return ApprovalConfig(
      required: raw['required'] == true,
      teamPhone: phone is String && phone.trim().isNotEmpty ? phone.trim() : null,
      open: (raw['open'] as String?) ?? '09:00',
      close: (raw['close'] as String?) ?? '18:00',
      days: days.isEmpty ? const [1, 2, 3, 4, 5, 6] : days,
    );
  }
}

/// One set of hiring details. Holds the exact pin and address of the owner's
/// own place: kept in memory only, never cached or reported.
class HiringValues {
  const HiringValues({required this.businessName, required this.type, required this.addressText, this.point, this.areaId});
  final String businessName;
  final EmployerType? type;
  final String addressText;
  final GeoPoint? point;
  final int? areaId;

  static HiringValues? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final lat = raw['lat'];
    final lng = raw['lng'];
    return HiringValues(
      businessName: (raw['business_name'] as String?) ?? '',
      type: EmployerType.parse(raw['business_type'] as String?),
      addressText: (raw['address_text'] as String?) ?? '',
      point: lat is num && lng is num ? GeoPoint(lat.toDouble(), lng.toDouble()) : null,
      areaId: (raw['area_id'] as num?)?.toInt(),
    );
  }

  @override
  String toString() => 'HiringValues(hidden)';
}

/// `get_my_hiring_details`: the approved details and a waiting change, if any.
class HiringDetails {
  const HiringDetails({required this.current, this.pending, this.state, this.changedFields = const []});
  final HiringValues current;
  final HiringValues? pending;
  final ApprovalState? state;
  final List<String> changedFields;

  static HiringDetails? fromJson(Object? raw) {
    if (raw is! Map || raw['ok'] != true) return null;
    final current = HiringValues.fromJson(raw['current']);
    if (current == null) return null;
    return HiringDetails(
      current: current,
      pending: HiringValues.fromJson(raw['pending']),
      state: ApprovalState.parse(raw['approval_state']),
      changedFields: [if (raw['changed_fields'] is List) for (final f in raw['changed_fields'] as List) if (f is String) f],
    );
  }
}

/// What the app sends to `upsert_employer_profile`.
class HiringUpdate {
  const HiringUpdate({required this.businessName, required this.type, required this.addressText, required this.point, this.areaId});
  final String businessName;
  final EmployerType type;
  final String addressText;
  final GeoPoint point;

  /// Null keeps the current area (the pin did not really move).
  final int? areaId;
}

/// What a details write answered.
class HiringSaveResult {
  const HiringSaveResult({this.textRejected = false, this.state, this.staged = false});
  final bool textRejected;
  final ApprovalState? state;

  /// Posting pauses until the team checks the change.
  final bool staged;
}
