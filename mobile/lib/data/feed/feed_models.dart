import 'package:flutter/foundation.dart';

import '../employer/job_models.dart' show PayType;
import '../work/work_models.dart' show OwnApplication;

/// Slice 3 data: the worker's job feed and the job detail.
///
/// Both parsers are allow-lists: they read the keys of the contract
/// (`nearby_jobs` 24 keys, `get_job` 28 keys, SLICE0_LOG slice 3) and nothing
/// else. An extra key in a response is dropped here and can never reach the
/// screen, the cache or a report (S3-50).

/// `open` has free places; `standbyOpen` is full with a free backup place.
enum ListingState {
  open,
  standbyOpen;

  static ListingState? parse(String? s) => switch (s) {
    'open' => ListingState.open,
    'standby_open' => ListingState.standbyOpen,
    _ => null,
  };

  String get wire => this == ListingState.open ? 'open' : 'standby_open';
}

/// What the server could show of the place. Anything not `exact` is treated as
/// approximate, the private choice.
enum PlaceExposure {
  exact,
  approx;

  static PlaceExposure parse(String? s) => s == 'exact' ? PlaceExposure.exact : PlaceExposure.approx;
}

PayType? _payType(String? s) {
  for (final t in PayType.values) {
    if (t.wire == s) return t;
  }
  return null;
}

int? _int(Object? v) => v is num ? v.toInt() : null;

DateTime? _time(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;

/// The four values of the last row the server needs to give the next page.
@immutable
class FeedCursor {
  const FeedCursor({required this.rank, required this.day, required this.dist, required this.id});
  final int rank;
  final String day;
  final int dist;
  final String id;

  Map<String, dynamic> toParams() => {'p_after_rank': rank, 'p_after_day': day, 'p_after_dist': dist, 'p_after_id': id};
}

/// One row of the feed. Holds no coordinates, no employer id, no phone and no
/// address. [sortDistM] is kept in memory only as part of the paging cursor.
@immutable
class FeedJob {
  const FeedJob({
    required this.id,
    required this.title,
    required this.categorySlug,
    required this.payType,
    required this.payInr,
    required this.startAt,
    required this.endAt,
    required this.listingState,
    required this.spotsLeft,
    required this.backupSpotsLeft,
    required this.exposure,
    required this.employerLabel,
    required this.istDay,
    this.payMaxInr,
    this.publicRadiusM = 0,
    this.distanceM,
    this.bandLoKm,
    this.bandHiKm,
    this.areaId,
    this.areaName,
    this.rating,
    this.ratingCount = 0,
    this.rescueRank = 1,
    this.sortDistM,
    this.blockedReason,
  });

  /// The code `apply_to_job` would answer for this worker (RESTRICTED_ONE_BOOKING,
  /// RESTRICTED_SHORT_NOTICE, APPLICATIONS_PAUSED), or null. A server word, never worked out here.
  final String? blockedReason;

  final String id;
  final String title;
  final String categorySlug;
  final PayType payType;
  final int payInr;
  final int? payMaxInr;
  final DateTime startAt;
  final DateTime endAt;
  final ListingState listingState;
  final int spotsLeft;
  final int backupSpotsLeft;
  final PlaceExposure exposure;
  final int publicRadiusM;

  /// Exact jobs only, in 100 m steps.
  final int? distanceM;
  final int? bandLoKm;
  final int? bandHiKm;
  final int? areaId;
  final String? areaName;

  /// The label workers see: a business name, or "Home in {area}" for a household.
  final String employerLabel;
  final double? rating;
  final int ratingCount;

  /// The IST calendar day of the start, `yyyy-MM-dd`.
  final String istDay;

  /// 0 for a same-day rescue row of this worker, otherwise 1.
  final int rescueRank;
  final int? sortDistM;

  bool get isApproximate => exposure == PlaceExposure.approx;
  bool get isStandby => listingState == ListingState.standbyOpen;
  bool get isRescue => rescueRank == 0;

  FeedCursor? get cursor =>
      sortDistM == null ? null : FeedCursor(rank: rescueRank, day: istDay, dist: sortDistM!, id: id);

  /// Reads one feed row. Null when a required key is missing or malformed, so
  /// a broken row is dropped instead of shown half-empty.
  static FeedJob? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final j = raw.cast<String, dynamic>();
    final id = j['job_id'];
    final title = j['title'];
    final slug = j['category_slug'];
    final pay = _payType(j['pay_type'] as String?);
    final amount = _int(j['pay_min_inr']);
    final start = _time(j['start_at']);
    final end = _time(j['end_at']);
    final state = ListingState.parse(j['listing_state'] as String?);
    final day = j['ist_day'];
    if (id is! String || title is! String || slug is! String || pay == null || amount == null) return null;
    if (start == null || end == null || state == null || day is! String) return null;
    return FeedJob(
      id: id,
      title: title,
      categorySlug: slug,
      payType: pay,
      payInr: amount,
      payMaxInr: _int(j['pay_max_inr']),
      startAt: start,
      endAt: end,
      listingState: state,
      spotsLeft: _int(j['spots_left']) ?? 0,
      backupSpotsLeft: _int(j['backup_spots_left']) ?? 0,
      exposure: PlaceExposure.parse(j['location_exposure'] as String?),
      publicRadiusM: _int(j['public_radius_m']) ?? 0,
      distanceM: _int(j['distance_m']),
      bandLoKm: _int(j['band_lo_km']),
      bandHiKm: _int(j['band_hi_km']),
      areaId: _int(j['area_id']),
      areaName: (j['area_name'] as String?)?.trim().isEmpty ?? true ? null : (j['area_name'] as String).trim(),
      employerLabel: (j['employer_name'] as String?) ?? '',
      rating: (j['employer_rating'] as num?)?.toDouble(),
      ratingCount: _int(j['employer_rating_count']) ?? 0,
      istDay: day,
      rescueRank: _int(j['rescue_rank']) == 0 ? 0 : 1,
      blockedReason: BlockedReason.known(j['blocked_reason']),
      sortDistM: _int(j['sort_dist_m']),
    );
  }

  /// The cache copy: the same allow-list minus [sortDistM] (finer than the
  /// band, so it never goes to disk). Rows from the cache cannot be paged.
  Map<String, dynamic> toCacheJson() => {
    'job_id': id,
    'title': title,
    'category_slug': categorySlug,
    'pay_type': payType.wire,
    'pay_min_inr': payInr,
    'pay_max_inr': payMaxInr,
    'start_at': startAt.toIso8601String(),
    'end_at': endAt.toIso8601String(),
    'listing_state': listingState.wire,
    'spots_left': spotsLeft,
    'backup_spots_left': backupSpotsLeft,
    'location_exposure': isApproximate ? 'approx' : 'exact',
    'public_radius_m': publicRadiusM,
    'distance_m': distanceM,
    'band_lo_km': bandLoKm,
    'band_hi_km': bandHiKm,
    'area_id': areaId,
    'area_name': areaName,
    'employer_name': employerLabel,
    'employer_rating': rating,
    'employer_rating_count': ratingCount,
    'ist_day': istDay,
    'rescue_rank': rescueRank,
  };
}

/// `get_job`: one job in full, before applying. Allow-listed.
@immutable
class JobDetail {
  const JobDetail({
    required this.job,
    required this.description,
    required this.requirements,
    required this.neededCount,
    required this.backupCount,
    this.lat,
    this.lng,
    this.businessType,
    this.jobStatus = 'open',
    this.underReview = false,
    this.applicationsOpen = true,
    this.mine,
    this.employerCancelsLate = false,
    this.lateReason,
    this.employerId,
  });

  /// The employer's account id when the server sends one (`employer_id`); the person Report and Block items show only with it.
  final String? employerId;

  /// Why the employer shows "Cancels late": late cancels, unsettled pay or both (null when the flag is off).
  final LateReason? lateReason;

  /// The feed-shaped part (title, pay, time, place text, label, rating).
  final FeedJob job;
  final String description;
  final String requirements;
  final int neededCount;
  final int backupCount;

  /// The PUBLISHED point only (the centre of the circle for an approximate
  /// job). Used to place the map and nothing else: never shown, never cached.
  final double? lat;
  final double? lng;

  /// Server value of `employer_business_type`, null for a household.
  final String? businessType;

  /// `jobs.status`: open, filled, cancelled, completed.
  final String jobStatus;
  final bool underReview;

  /// The server's answer to "may this worker apply now" (never computed here).
  final bool applicationsOpen;

  /// The caller's own application to this job, when there is one.
  final OwnApplication? mine;

  /// The "Cancels late" word for the employer (a yes or no, never a count).
  final bool employerCancelsLate;

  /// The requirement chips (the server stores them as one comma separated text).
  List<String> get requirementItems => [
    for (final p in requirements.split(RegExp(r'[,\n]')))
      if (p.trim().isNotEmpty) p.trim(),
  ];

  static JobDetail? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final j = raw.cast<String, dynamic>();
    // The detail has the feed's keys under the same names, so one parser serves both.
    final base = FeedJob.fromJson({...j, 'ist_day': j['ist_day'] ?? _istDayOf(j['start_at'])});
    if (base == null) return null;
    return JobDetail(
      job: base,
      description: (j['description'] as String?) ?? '',
      requirements: (j['requirements'] as String?) ?? '',
      neededCount: _int(j['needed_count']) ?? 0,
      backupCount: _int(j['backup_count']) ?? 0,
      lat: (j['lat'] as num?)?.toDouble(),
      lng: (j['lng'] as num?)?.toDouble(),
      businessType: j['employer_business_type'] as String?,
      jobStatus: (j['job_status'] as String?) ?? 'open',
      underReview: j['under_review'] == true,
      // Closed unless the server says it is open.
      applicationsOpen: j['applications_open'] == true,
      mine: OwnApplication.fromJson(j['my_application']),
      employerCancelsLate: j['employer_cancels_late'] == true,
      lateReason: LateReason.parse(j['employer_late_reason']),
      employerId: j['employer_id'] is String ? j['employer_id'] as String : null,
    );
  }
}

String _istDayOf(Object? startAt) {
  final t = _time(startAt);
  if (t == null) return '';
  final d = t.add(const Duration(hours: 5, minutes: 30));
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year.toString().padLeft(4, '0')}-${two(d.month)}-${two(d.day)}';
}

/// One category as the `categories` table holds it (active rows only).
@immutable
class FeedCategory {
  const FeedCategory({required this.slug, required this.labelEn});
  final String slug;
  final String labelEn;
}

/// Day choices of the feed (G27). All of them mean Kottayam (IST) days.
enum DayChoice { any, today, tomorrow, next7, picked }

/// What the worker filters by. One value shared by the chips and the sheet.
/// [distanceKm] null means the profile distance.
@immutable
class FeedFilters {
  const FeedFilters({
    this.day = DayChoice.any,
    this.pickedDay,
    this.categories = const {},
    this.payType,
    this.payMin,
    this.distanceKm,
  });

  final DayChoice day;

  /// The picked calendar day (only its year, month and day count).
  final DateTime? pickedDay;
  final Set<String> categories;
  final PayType? payType;
  final int? payMin;
  final int? distanceKm;

  static const FeedFilters none = FeedFilters();

  bool get hasDay => day != DayChoice.any;
  bool get hasPay => payType != null;

  /// Everything except the distance. When this is on and nothing is found, the
  /// empty state says "No jobs match" (T5).
  bool get hasContentFilters => hasDay || categories.isNotEmpty || hasPay;

  /// How many filter groups are in use (day, work type, pay, a chosen distance).
  int get groupCount =>
      (hasDay ? 1 : 0) + (categories.isNotEmpty ? 1 : 0) + (hasPay ? 1 : 0) + (distanceKm != null ? 1 : 0);

  FeedFilters copyWith({
    DayChoice? day,
    DateTime? pickedDay,
    Set<String>? categories,
    PayType? payType,
    int? payMin,
    int? distanceKm,
    bool clearPay = false,
    bool clearPayMin = false,
    bool clearDistance = false,
  }) => FeedFilters(
    day: day ?? this.day,
    pickedDay: day != null && day != DayChoice.picked ? null : (pickedDay ?? this.pickedDay),
    categories: categories ?? this.categories,
    payType: clearPay ? null : (payType ?? this.payType),
    payMin: (clearPay || clearPayMin) ? null : (payMin ?? this.payMin),
    distanceKm: clearDistance ? null : (distanceKm ?? this.distanceKm),
  );

  /// A key that is the same for the same filters, for the cache.
  String get key {
    final cats = categories.toList()..sort();
    final d = pickedDay == null ? '' : '${pickedDay!.year}-${pickedDay!.month}-${pickedDay!.day}';
    return '${day.name}|$d|${cats.join(',')}|${payType?.wire ?? ''}|${payMin ?? ''}|${distanceKm ?? ''}';
  }

  @override
  bool operator ==(Object other) => other is FeedFilters && other.key == key;

  @override
  int get hashCode => key.hashCode;
}

/// The values from `get_public_config().limits.feed`, with the plan's defaults
/// while the config is not loaded.
@immutable
class FeedConfig {
  const FeedConfig({
    this.pageSize = 20,
    this.minMinutesBeforeStart = 30,
    this.thinSupplyThreshold = 4,
    this.fartherMax = 5,
    this.radiusMaxM = 50000,
    this.distanceOptionsKm = const [5, 10, 25, 50],
    this.payMinOptions = const {
      PayType.perDay: [500, 700, 1000],
      PayType.perHour: [60, 100, 150],
      PayType.fixed: [1000, 3000, 5000],
    },
  });

  final int pageSize;
  final int minMinutesBeforeStart;
  final int thinSupplyThreshold;
  final int fartherMax;
  final int radiusMaxM;

  /// Distance chips in km; the largest one means "Anywhere in Kottayam".
  final List<int> distanceOptionsKm;
  final Map<PayType, List<int>> payMinOptions;

  int get anywhereKm => distanceOptionsKm.isEmpty ? radiusMaxM ~/ 1000 : distanceOptionsKm.last;

  factory FeedConfig.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const FeedConfig();
    const d = FeedConfig();
    List<int> ints(Object? v, List<int> fallback) {
      if (v is! List) return fallback;
      final out = [
        for (final e in v)
          if (e is num) e.toInt(),
      ];
      return out.isEmpty ? fallback : out;
    }

    final pm = (j['pay_min_options'] as Map?)?.cast<String, dynamic>() ?? const {};
    return FeedConfig(
      pageSize: _int(j['page_size']) ?? d.pageSize,
      minMinutesBeforeStart: _int(j['min_minutes_before_start']) ?? d.minMinutesBeforeStart,
      thinSupplyThreshold: _int(j['thin_supply_threshold']) ?? d.thinSupplyThreshold,
      fartherMax: _int(j['farther_max']) ?? d.fartherMax,
      radiusMaxM: _int(j['radius_max_m']) ?? d.radiusMaxM,
      distanceOptionsKm: ints(j['distance_options_km'], d.distanceOptionsKm),
      payMinOptions: {
        PayType.perDay: ints(pm['per_day'], d.payMinOptions[PayType.perDay]!),
        PayType.perHour: ints(pm['per_hour'], d.payMinOptions[PayType.perHour]!),
        PayType.fixed: ints(pm['fixed'], d.payMinOptions[PayType.fixed]!),
      },
    );
  }
}

/// One call to `nearby_jobs`, as the app builds it. Never holds coordinates.
@immutable
class FeedQuery {
  const FeedQuery({
    required this.areaId,
    required this.radiusM,
    this.dateFrom,
    this.dateTo,
    this.categories = const [],
    this.payType,
    this.payMin,
    this.limit = 20,
    this.cursor,
    this.beyondM,
  });

  final int areaId;
  final int radiusM;

  /// IST calendar days, `yyyy-MM-dd`.
  final String? dateFrom;
  final String? dateTo;
  final List<String> categories;
  final PayType? payType;
  final int? payMin;
  final int limit;
  final FeedCursor? cursor;

  /// "Farther away" only: list jobs farther than this many metres.
  final int? beyondM;

  Map<String, dynamic> toParams() => {
    'p_area_id': areaId,
    'p_radius_m': radiusM,
    'p_date_from': ?dateFrom,
    'p_date_to': ?dateTo,
    if (categories.isNotEmpty) 'p_category_slugs': categories,
    if (payType != null) 'p_pay_type': payType!.wire,
    'p_pay_min': ?payMin,
    'p_limit': limit,
    'p_beyond_m': ?beyondM,
    ...?cursor?.toParams(),
  };
}

/// The three reasons the server may give for blocking an application (slice 6 round 2).
abstract final class BlockedReason {
  static const oneBooking = 'RESTRICTED_ONE_BOOKING';
  static const shortNotice = 'RESTRICTED_SHORT_NOTICE';
  static const paused = 'APPLICATIONS_PAUSED';

  /// The code when it is one of the three, else null (a word this build does not know never blocks anything).
  static String? known(Object? v) => v == oneBooking || v == shortNotice || v == paused ? v as String : null;
}

/// `employer_late_reason` of `get_job`.
enum LateReason {
  lateCancels,
  unsettledPay,
  both;

  static LateReason? parse(Object? s) => switch (s) {
    'late_cancels' => lateCancels,
    'unsettled_pay' => unsettledPay,
    'both' => both,
    _ => null,
  };
}
