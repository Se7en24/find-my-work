import 'package:flutter/foundation.dart';

import '../employer/job_models.dart' show PayType;

/// Slice 4 data: applications, applicants, bookings and the two previews.
///
/// Every parser is an allow-list of the keys in the contract (SLICE0_LOG,
/// "Slice 4 backend"). A key the app does not know is dropped here, so it can
/// never reach a screen, a cache or a report. None of these types holds a
/// phone number except [Contact], which is never stored anywhere.

int? _int(Object? v) => v is num ? v.toInt() : null;
DateTime? _time(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;
String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;
Map<String, dynamic> _map(Object? v) => v is Map ? v.cast<String, dynamic>() : const {};
List<String> _strings(Object? v) => [
  if (v is List)
    for (final e in v)
      if (e is String) e,
];

PayType _pay(Object? v) => PayType.parse(v as String?);

/// The three fixed phrases a worker may send (S4-Q4). No free text exists.
enum ApplyNote {
  reachOnTime('reach_on_time'),
  haveExperience('have_experience'),
  haveBike('have_bike');

  const ApplyNote(this.wire);
  final String wire;

  static List<ApplyNote> parse(Iterable<String> codes) => [
    for (final n in values)
      if (codes.contains(n.wire)) n,
  ];
}

/// The `applications.status` values.
enum AppStatus {
  pending,
  accepted,
  backup,
  attended,
  rejected,
  released,
  jobCancelled,
  noShow,
  withdrawn,
  unknown;

  static AppStatus parse(Object? s) => switch (s) {
    'pending' => pending,
    'accepted' => accepted,
    'backup' => backup,
    'attended' => attended,
    'rejected' => rejected,
    'released' => released,
    'job_cancelled' => jobCancelled,
    'no_show' => noShow,
    'withdrawn' => withdrawn,
    _ => unknown,
  };

  String get wire => switch (this) {
    jobCancelled => 'job_cancelled',
    noShow => 'no_show',
    _ => name,
  };
}

/// The caller's own application, as `get_job` returns it (`my_application`).
@immutable
class OwnApplication {
  const OwnApplication({required this.id, required this.status, this.appliedAt, this.confirmed = false, this.standbyPosition});

  final String id;
  final AppStatus status;
  final DateTime? appliedAt;

  /// The worker already said "Yes, I'm coming".
  final bool confirmed;
  final int? standbyPosition;

  static OwnApplication? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final j = raw.cast<String, dynamic>();
    final id = j['application_id'];
    if (id is! String) return null;
    return OwnApplication(
      id: id,
      status: AppStatus.parse(j['status']),
      appliedAt: _time(j['applied_at']),
      confirmed: j['confirmed'] == true,
      standbyPosition: _int(j['standby_position']),
    );
  }
}

/// The My Jobs chips.
enum MyBucket {
  confirmed,
  pending,
  standby,
  closed;

  static MyBucket parse(Object? s) => values.firstWhere((b) => b.name == s, orElse: () => closed);
}

/// What the server offers to cancel (`cancel_action`).
enum CancelAction {
  withdraw('withdraw'),
  leaveStandby('leave_standby'),
  cancelBooking('cancel_booking');

  const CancelAction(this.wire);
  final String wire;

  static CancelAction? parse(Object? s) {
    for (final a in values) {
      if (a.wire == s) return a;
    }
    return null;
  }
}

/// One row of `my_applications` (18 keys plus 11 job keys). Safe to keep on
/// the phone for 24 hours: no phone, no address, no real name.
@immutable
class MyApplication {
  const MyApplication({
    required this.id,
    required this.jobId,
    required this.bucket,
    required this.status,
    required this.title,
    required this.categorySlug,
    required this.payType,
    required this.payInr,
    required this.startAt,
    required this.endAt,
    required this.employerName,
    this.appliedAt,
    this.decidedAt,
    this.jobStatus = 'open',
    this.underReview = false,
    this.approximate = true,
    this.areaName,
    this.standbyPosition,
    this.movedUp = false,
    this.canConfirm = false,
    this.confirmedAt,
    this.cancelAction,
    this.contactAllowed = false,
    this.contactExpiresAt,
    this.notes = const [],
  });

  final String id;
  final String jobId;
  final MyBucket bucket;
  final AppStatus status;
  final String title;
  final String categorySlug;
  final PayType payType;
  final int payInr;
  final DateTime startAt;
  final DateTime endAt;
  final String employerName;
  final DateTime? appliedAt;
  final DateTime? decidedAt;
  final String jobStatus;
  final bool underReview;
  final bool approximate;
  final String? areaName;
  final int? standbyPosition;
  final bool movedUp;
  final bool canConfirm;
  final DateTime? confirmedAt;
  final CancelAction? cancelAction;

  /// A yes or no from the server. Never a number.
  final bool contactAllowed;
  final DateTime? contactExpiresAt;
  final List<ApplyNote> notes;

  bool get isAccepted => status == AppStatus.accepted || status == AppStatus.attended;

  static MyApplication? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final j = raw.cast<String, dynamic>();
    final job = _map(j['job']);
    final id = j['application_id'];
    final jobId = j['job_id'];
    final title = job['title'];
    final start = _time(job['start_at']);
    final end = _time(job['end_at']);
    if (id is! String || jobId is! String || title is! String || start == null || end == null) return null;
    return MyApplication(
      id: id,
      jobId: jobId,
      bucket: MyBucket.parse(j['bucket']),
      status: AppStatus.parse(j['status']),
      title: title,
      categorySlug: (job['category_slug'] as String?) ?? 'other',
      payType: _pay(job['pay_type']),
      payInr: _int(job['pay_min_inr']) ?? 0,
      startAt: start,
      endAt: end,
      employerName: (j['employer_name'] as String?) ?? '',
      appliedAt: _time(j['applied_at']),
      decidedAt: _time(j['decided_at']),
      jobStatus: (job['job_status'] as String?) ?? 'open',
      underReview: job['under_review'] == true,
      approximate: job['location_exposure'] != 'exact',
      areaName: _text(job['area_name']),
      standbyPosition: _int(j['standby_position']),
      movedUp: j['moved_up'] == true,
      canConfirm: j['can_confirm'] == true,
      confirmedAt: _time(j['confirmed_at']),
      cancelAction: CancelAction.parse(j['cancel_action']),
      contactAllowed: j['contact_allowed'] == true,
      contactExpiresAt: _time(j['contact_expires_at']),
      notes: ApplyNote.parse(_strings(j['notes'])),
    );
  }

  /// The saved copy: the same allow-list, nothing more.
  Map<String, dynamic> toCacheJson() => {
    'application_id': id,
    'job_id': jobId,
    'bucket': bucket.name,
    'status': status.wire,
    'applied_at': appliedAt?.toIso8601String(),
    'decided_at': decidedAt?.toIso8601String(),
    'job': {
      'title': title,
      'category_slug': categorySlug,
      'pay_type': payType.wire,
      'pay_min_inr': payInr,
      'start_at': startAt.toIso8601String(),
      'end_at': endAt.toIso8601String(),
      'job_status': jobStatus,
      'under_review': underReview,
      'location_exposure': approximate ? 'approx' : 'exact',
      'area_name': areaName,
    },
    'employer_name': employerName,
    'standby_position': standbyPosition,
    'moved_up': movedUp,
    'can_confirm': canConfirm,
    'confirmed_at': confirmedAt?.toIso8601String(),
    'cancel_action': cancelAction?.wire,
    'contact_allowed': contactAllowed,
    'contact_expires_at': contactExpiresAt?.toIso8601String(),
    'notes': [for (final n in notes) n.wire],
  };
}

/// The `next_cursor {at, id}` of both lists. [at] is passed back as received.
@immutable
class ListCursor {
  const ListCursor(this.at, this.id);
  final String at;
  final String id;

  static ListCursor? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final at = raw['at'];
    final id = raw['id'];
    return at is String && id is String ? ListCursor(at, id) : null;
  }
}

@immutable
class MyApplicationsPage {
  const MyApplicationsPage({required this.items, this.counts = const {}, this.asOf, this.next});
  final List<MyApplication> items;
  final Map<MyBucket, int> counts;
  final DateTime? asOf;
  final ListCursor? next;

  static MyApplicationsPage? fromJson(Object? raw) {
    if (raw is! Map || raw['ok'] != true || raw['items'] is! List) return null;
    final counts = _map(raw['counts']);
    return MyApplicationsPage(
      items: [for (final r in raw['items'] as List) ?MyApplication.fromJson(r)],
      counts: {for (final b in MyBucket.values) b: _int(counts[b.name]) ?? 0},
      asOf: _time(raw['as_of']),
      next: ListCursor.fromJson(raw['next_cursor']),
    );
  }
}

/// The employer's applicant chips (`p_status`).
enum ApplicantBucket { pending, confirmed, backup, closed }

/// The two pills only (D28, S4-Q3).
enum ReliabilityPill { fresh, low }

/// `contact_state` of an applicant row.
enum ContactState {
  none,
  waitingWorker,
  available,
  expired;

  static ContactState parse(Object? s) => switch (s) {
    'waiting_worker_confirm' => waitingWorker,
    'available' => available,
    'expired' => expired,
    _ => none,
  };
}

/// One row of `list_applicants` (16 keys). First name and initial only; no
/// user id, phone, photo, area or score exists in this type.
@immutable
class ApplicantRow {
  const ApplicantRow({
    required this.applicationId,
    required this.status,
    required this.displayName,
    this.appliedAt,
    this.pill,
    this.rating,
    this.ratingCount = 0,
    this.jobsDone = 0,
    this.notes = const [],
    this.backupPosition,
    this.saidYes = false,
    this.contactState = ContactState.none,
    this.canUnaccept = false,
    this.canSwap = false,
  });

  final String applicationId;
  final AppStatus status;
  final String displayName;
  final DateTime? appliedAt;
  final ReliabilityPill? pill;
  final double? rating;
  final int ratingCount;
  final int jobsDone;
  final List<ApplyNote> notes;
  final int? backupPosition;
  final bool saidYes;
  final ContactState contactState;
  final bool canUnaccept;
  final bool canSwap;

  /// The first word of [displayName] ("Arun" of "Arun K.").
  String get firstName => displayName.split(' ').first;

  static ApplicantRow? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final j = raw.cast<String, dynamic>();
    final id = j['application_id'];
    if (id is! String) return null;
    return ApplicantRow(
      applicationId: id,
      status: AppStatus.parse(j['status']),
      displayName: _text(j['display_name']) ?? 'Worker',
      appliedAt: _time(j['applied_at']),
      pill: switch (j['reliability_label']) {
        'new' => ReliabilityPill.fresh,
        'low' => ReliabilityPill.low,
        _ => null,
      },
      rating: (j['rating_avg'] as num?)?.toDouble(),
      ratingCount: _int(j['rating_count']) ?? 0,
      jobsDone: _int(j['jobs_done']) ?? 0,
      notes: ApplyNote.parse(_strings(j['notes'])),
      backupPosition: _int(j['backup_position']),
      saidYes: j['said_yes'] == true,
      contactState: ContactState.parse(j['contact_state']),
      canUnaccept: j['can_unaccept'] == true,
      canSwap: j['can_swap'] == true,
    );
  }
}

/// The job header of `list_applicants`.
@immutable
class ApplicantJob {
  const ApplicantJob({
    required this.jobId,
    required this.title,
    required this.startAt,
    required this.endAt,
    required this.neededCount,
    required this.confirmedCount,
    required this.backupCount,
    required this.backupFilled,
    this.status = 'open',
    this.underReview = false,
  });

  final String jobId;
  final String title;
  final String status;
  final DateTime startAt;
  final DateTime endAt;
  final int neededCount;
  final int confirmedCount;
  final int backupCount;
  final int backupFilled;
  final bool underReview;

  static ApplicantJob? fromJson(Object? raw) {
    final j = _map(raw);
    final id = j['job_id'];
    final start = _time(j['start_at']);
    final end = _time(j['end_at']);
    if (id is! String || start == null || end == null) return null;
    return ApplicantJob(
      jobId: id,
      title: (j['title'] as String?) ?? '',
      status: (j['status'] as String?) ?? 'open',
      startAt: start,
      endAt: end,
      neededCount: _int(j['needed_count']) ?? 0,
      confirmedCount: _int(j['confirmed_count']) ?? 0,
      backupCount: _int(j['backup_count']) ?? 0,
      backupFilled: _int(j['backup_filled']) ?? 0,
      underReview: j['under_review'] == true,
    );
  }
}

@immutable
class ApplicantsPage {
  const ApplicantsPage({required this.job, required this.items, this.counts = const {}, this.next});
  final ApplicantJob job;
  final List<ApplicantRow> items;
  final Map<ApplicantBucket, int> counts;
  final ListCursor? next;

  static ApplicantsPage? fromJson(Object? raw) {
    if (raw is! Map || raw['ok'] != true || raw['items'] is! List) return null;
    final job = ApplicantJob.fromJson(raw['job']);
    if (job == null) return null;
    final counts = _map(raw['counts']);
    return ApplicantsPage(
      job: job,
      items: [for (final r in raw['items'] as List) ?ApplicantRow.fromJson(r)],
      counts: {for (final b in ApplicantBucket.values) b: _int(counts[b.name]) ?? 0},
      next: ListCursor.fromJson(raw['next_cursor']),
    );
  }
}

/// `get_contact`. Lives only for the moment between a tap and the dialler: it
/// is never put in a state object, a cache, a log or a report, and its
/// [toString] hides the number.
class Contact {
  const Contact({required this.phoneE164, required this.whatsappUrl});
  final String phoneE164;
  final String whatsappUrl;

  static Contact? fromJson(Object? raw) {
    final j = _map(raw);
    final phone = j['phone_e164'];
    final wa = j['whatsapp_url'];
    if (phone is! String || wa is! String) return null;
    return Contact(phoneE164: phone, whatsappUrl: wa);
  }

  @override
  String toString() => 'Contact(hidden)';
}

/// `get_job_location`: the exact place and the employer's real name for a
/// confirmed worker. Kept in memory only while the booking screen is open.
class JobPlace {
  const JobPlace({this.lat, this.lng, this.address, this.employerName});
  final double? lat;
  final double? lng;
  final String? address;
  final String? employerName;

  static JobPlace? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final j = raw.cast<String, dynamic>();
    return JobPlace(
      lat: (j['lat'] as num?)?.toDouble(),
      lng: (j['lng'] as num?)?.toDouble(),
      address: _text(j['address_hint']),
      employerName: _text(j['employer_name']),
    );
  }

  @override
  String toString() => 'JobPlace(hidden)';
}

/// Why a worker cancels a confirmed booking (the five K13 rows, `p_reason`).
/// It is sent once with the cancel and held nowhere else: not in app state, the
/// saved list, a log or a report.
enum WorkerCancelReason {
  emergency('emergency'),
  unsafe('unsafe'),
  transport('transport'),
  otherJob('other_job'),
  other('other');

  const WorkerCancelReason(this.wire);
  final String wire;

  /// The two reasons the founder reviews ("We will review this.").
  bool get isReviewed => this == emergency || this == unsafe;
}

/// `get_cancel_preview`.
@immutable
class CancelPreview {
  const CancelPreview({required this.kind, this.lateFrom, this.wouldBeExcused = false});

  /// `none`, `free`, `early` or `late`.
  final String kind;

  /// A cancel from this moment on counts as late.
  final DateTime? lateFrom;
  final bool wouldBeExcused;

  static CancelPreview? fromJson(Object? raw) {
    final j = _map(raw);
    if (j['ok'] != true) return null;
    return CancelPreview(
      kind: (j['kind'] as String?) ?? 'none',
      lateFrom: _time(j['late_from']),
      wouldBeExcused: j['would_be_excused'] == true,
    );
  }
}

/// `get_remove_preview`: the server's tier and words for removing a worker.
@immutable
class RemovePreview {
  const RemovePreview({
    required this.tier,
    required this.workerName,
    this.available = true,
    this.amountInr = 0,
    this.capInr = 0,
    this.backupMovesUp = false,
    this.backupName,
    this.reasons = const [],
  });

  final int tier;
  final String workerName;
  final bool available;
  final int amountInr;
  final int capInr;
  final bool backupMovesUp;
  final String? backupName;
  final List<String> reasons;

  static RemovePreview? fromJson(Object? raw) {
    final j = _map(raw);
    final tier = _int(j['tier']);
    if (j['ok'] != true || tier == null) return null;
    return RemovePreview(
      tier: tier,
      workerName: _text(j['worker_name']) ?? 'Worker',
      available: j['available'] == true,
      amountInr: _int(j['amount_inr']) ?? 0,
      capInr: _int(j['cap_inr']) ?? 0,
      backupMovesUp: j['backup_moves_up'] == true,
      backupName: _text(j['backup_name']),
      reasons: _strings(j['reasons']),
    );
  }
}

/// `apply_to_job`. [messageRejected] is the HTTP 200 refusal of a note.
@immutable
class ApplyResult {
  const ApplyResult({this.applicationId, this.standbyOnly = false, this.messageRejected = false});
  final String? applicationId;
  final bool standbyOnly;
  final bool messageRejected;
}

/// `decide_application` answer.
enum DecideOutcome { confirmed, backup, rejected }

/// `withdraw_application` answer.
@immutable
class WithdrawResult {
  const WithdrawResult({this.cancelKind, this.free = false, this.excused = false});
  final String? cancelKind;
  final bool free;
  final bool excused;
}
