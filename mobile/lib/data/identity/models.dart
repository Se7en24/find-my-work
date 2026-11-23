import 'package:flutter/foundation.dart';

import '../../core/mode.dart';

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
  const EmployerSummary({required this.businessName, required this.type, required this.areaId});
  final String businessName;
  final EmployerType? type;
  final int? areaId;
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

  Me copyWith({AppMode? activeMode, bool? hasSeeker, bool? hasEmployer}) => Me(
    userId: userId,
    nextStep: nextStep,
    canUseApp: canUseApp,
    displayName: displayName,
    activeMode: activeMode ?? this.activeMode,
    hasSeeker: hasSeeker ?? this.hasSeeker,
    hasEmployer: hasEmployer ?? this.hasEmployer,
    seeker: seeker,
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

@immutable
class PublicConfig {
  const PublicConfig({required this.termsVersion, required this.privacyVersion, required this.bounds});
  final String termsVersion;
  final String privacyVersion;
  final PilotBounds bounds;

  factory PublicConfig.fromJson(Map<String, dynamic> j) {
    final v = (j['versions'] as Map?)?.cast<String, dynamic>() ?? const {};
    final loc = (j['location'] as Map?)?.cast<String, dynamic>() ?? const {};
    return PublicConfig(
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
