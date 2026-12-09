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
  });

  final String userId;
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
  );

  factory Me.fromJson(Map<String, dynamic> j) {
    final spaces = (j['spaces'] as Map?)?.cast<String, dynamic>() ?? const {};
    final s = (j['seeker'] as Map?)?.cast<String, dynamic>();
    final e = (j['employer'] as Map?)?.cast<String, dynamic>();
    final t = (j['terms_to_accept'] as Map?)?.cast<String, dynamic>();
    return Me(
      userId: j['user_id'] as String? ?? '',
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
  });
  final String termsVersion;
  final String privacyVersion;
  final PilotBounds bounds;
  final PayRules pay;

  /// Feed rules (page size, thin supply, distance and pay options).
  final FeedConfig feed;

  /// How often the S4 screens refresh while visible (`limits.apply.poll_seconds`).
  final int pollSeconds;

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
    );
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
