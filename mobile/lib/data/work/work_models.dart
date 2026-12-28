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
  const OwnApplication({
    required this.id,
    required this.status,
    this.appliedAt,
    this.confirmed = false,
    this.standbyPosition,
    this.flagAt,
  });

  final String id;

  /// When the "No reply" flag is due (server time); null once answered or flagged.
  final DateTime? flagAt;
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
      flagAt: _time(j['flag_at']),
    );
  }
}

/// The My Jobs chips.
enum MyBucket {
  confirmed,
  pending,
  standby,
  done,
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

/// The attendance outcome the server states for a finished job (`outcome`).
enum AttendanceOutcome {
  attended,
  noShow,
  notMarked;

  static AttendanceOutcome? parse(Object? s) => switch (s) {
    'attended' => attended,
    'no_show' => noShow,
    'not_marked' => notMarked,
    _ => null,
  };

  String get wire => switch (this) {
    noShow => 'no_show',
    notMarked => 'not_marked',
    attended => 'attended',
  };
}

/// Why an application sits in Closed (`closed_reason`).
enum ClosedReason {
  notSelected('not_selected'),
  withdrew('withdrew'),
  removed('removed'),
  notNeeded('not_needed'),
  jobCancelled('job_cancelled'),
  jobEnded('job_ended'),
  released('released');

  const ClosedReason(this.wire);
  final String wire;

  static ClosedReason? parse(Object? s) {
    for (final r in values) {
      if (r.wire == s) return r;
    }
    return null;
  }
}

/// The word of a compensation record, as the server states it (never computed
/// on the phone).
enum CompState {
  owed('owed'),
  employerSaysPaid('employer_says_paid'),
  received('received'),
  closedAutomatically('closed_automatically'),
  underReview('under_review');

  const CompState(this.wire);
  final String wire;

  static CompState? parse(Object? s) {
    for (final c in values) {
      if (c.wire == s) return c;
    }
    return null;
  }

  /// Money still to be settled: it blocks posting and keeps contact open.
  bool get isOpen => this == owed || this == employerSaysPaid;
}

/// One row of `my_applications` (25 keys plus 11 job keys). Safe to keep on
/// the phone for 24 hours: no phone, no address, no real name. The worker's own
/// owed amount and its status word are kept (own money only).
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
    this.awaitingCompletion = false,
    this.outcome,
    this.completedAt,
    this.closedAutomatically = false,
    this.compensationId,
    this.compensationStatus,
    this.compensationInr,
    this.rescueDay,
    this.closedReason,
    this.wasBooked = false,
    this.flagAt,
    this.paidState,
    this.rated = false,
    this.canRate = false,
    this.rateUntil,
    this.disputeState,
    this.canDispute = false,
    this.employerId,
  });

  /// The employer's account id when the server sends one (`employer_id`).
  final String? employerId;

  /// Slice 6: the worker's own paid answer (null unless the slot was Came and completed).
  final PaidState? paidState;

  /// The worker already rated the employer for this slot.
  final bool rated;
  final bool canRate;

  /// When rating closes (server time).
  final DateTime? rateUntil;

  /// Null, or the state of the worker's dispute of a No-show.
  final DisputeState? disputeState;
  final bool canDispute;

  /// When the "No reply" flag is due; null once the worker said Yes or was flagged.
  final DateTime? flagAt;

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

  /// The job ended but the employer has not marked attendance yet.
  final bool awaitingCompletion;
  final AttendanceOutcome? outcome;
  final DateTime? completedAt;
  final bool closedAutomatically;

  /// The record to settle. Never saved on the phone.
  final String? compensationId;
  final CompState? compensationStatus;

  /// The worker's own amount; null while the cancel is under review.
  final int? compensationInr;

  /// `YYYY-MM-DD` (IST): the day whose jobs show first (display only).
  final String? rescueDay;
  final ClosedReason? closedReason;

  /// Money is owed to this worker for this job and not yet settled.
  bool get isOwed => compensationStatus?.isOpen ?? false;

  /// The server's flag: this worker was Confirmed when the booking ended (false
  /// for a pending or standby application).
  final bool wasBooked;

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
      awaitingCompletion: j['awaiting_completion'] == true,
      outcome: AttendanceOutcome.parse(j['outcome']),
      completedAt: _time(j['completed_at']),
      closedAutomatically: j['closed_automatically'] == true,
      compensationId: _text(j['compensation_id']),
      compensationStatus: CompState.parse(j['compensation_status']),
      compensationInr: _int(j['compensation_inr']),
      rescueDay: _text(j['rescue_day']),
      closedReason: ClosedReason.parse(j['closed_reason']),
      wasBooked: j['was_booked'] == true,
      flagAt: _time(j['flag_at']),
      paidState: PaidState.parse(j['paid_state']),
      rated: j['rated'] == true,
      canRate: j['can_rate'] == true,
      rateUntil: _time(j['rate_until']),
      disputeState: DisputeState.parse(j['dispute_state']),
      canDispute: j['can_dispute'] == true,
      employerId: j['employer_id'] is String ? j['employer_id'] as String : null,
    );
  }

  /// Same row with the slice 6 answers of a call replaced (the fake server and optimistic screens use it).
  MyApplication withSlice6({PaidState? paidState, bool? rated, bool? canRate, DisputeState? disputeState, bool? canDispute}) =>
      MyApplication(
        id: id,
        jobId: jobId,
        bucket: bucket,
        status: status,
        title: title,
        categorySlug: categorySlug,
        payType: payType,
        payInr: payInr,
        startAt: startAt,
        endAt: endAt,
        employerName: employerName,
        appliedAt: appliedAt,
        decidedAt: decidedAt,
        jobStatus: jobStatus,
        underReview: underReview,
        approximate: approximate,
        areaName: areaName,
        standbyPosition: standbyPosition,
        movedUp: movedUp,
        canConfirm: canConfirm,
        confirmedAt: confirmedAt,
        cancelAction: cancelAction,
        contactAllowed: contactAllowed,
        contactExpiresAt: contactExpiresAt,
        notes: notes,
        awaitingCompletion: awaitingCompletion,
        outcome: outcome,
        completedAt: completedAt,
        closedAutomatically: closedAutomatically,
        compensationId: compensationId,
        compensationStatus: compensationStatus,
        compensationInr: compensationInr,
        rescueDay: rescueDay,
        closedReason: closedReason,
        wasBooked: wasBooked,
        flagAt: flagAt,
        paidState: paidState ?? this.paidState,
        rated: rated ?? this.rated,
        canRate: canRate ?? this.canRate,
        rateUntil: rateUntil,
        disputeState: disputeState ?? this.disputeState,
        canDispute: canDispute ?? this.canDispute,
        employerId: employerId,
      );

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
    'awaiting_completion': awaitingCompletion,
    'outcome': outcome?.wire,
    'completed_at': completedAt?.toIso8601String(),
    'closed_automatically': closedAutomatically,
    'compensation_status': compensationStatus?.wire,
    'compensation_inr': compensationInr,
    'rescue_day': rescueDay,
    'closed_reason': closedReason?.wire,
    'was_booked': wasBooked,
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
    this.attendance,
    this.attendanceMarkedAt,
    this.canCorrectUntil,
    this.rated = false,
    this.canRate = false,
    this.rateUntil,
    this.disputed = false,
    this.workerId,
  });

  /// The worker's account id when the server sends one (`worker_id`); never a phone.
  final String? workerId;

  /// Slice 6: the employer rated this worker; may still rate; until when (server time).
  final bool rated;
  final bool canRate;
  final DateTime? rateUntil;

  /// A worker questioned the mark, and the 48 hour correction window is still open.
  final bool disputed;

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

  /// The employer's own mark: `attended` or `no_show`. Null until marked.
  final AttendanceOutcome? attendance;
  final DateTime? attendanceMarkedAt;

  /// Until when the mark may be changed (the server states it; null when closed).
  final DateTime? canCorrectUntil;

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
      attendance: switch (j['attendance']) {
        'attended' => AttendanceOutcome.attended,
        'no_show' => AttendanceOutcome.noShow,
        _ => null,
      },
      attendanceMarkedAt: _time(j['attendance_marked_at']),
      canCorrectUntil: _time(j['can_correct_until']),
      rated: j['rated'] == true,
      canRate: j['can_rate'] == true,
      rateUntil: _time(j['rate_until']),
      disputed: j['disputed'] == true,
      workerId: j['worker_id'] is String ? j['worker_id'] as String : null,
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
    this.completedAt,
    this.autoClosed = false,
    this.canComplete = false,
    this.autoCompleteAt,
    this.paidConfirmed,
  });

  /// "Paid confirmed x of y" for a marked-complete job (null otherwise). Never who answered.
  final ({int confirmed, int total})? paidConfirmed;

  final String jobId;
  final String title;
  final String status;

  /// The server's moment of the job (slice 5a): marked, closed by itself, ready to mark.
  final DateTime? completedAt;
  final bool autoClosed;
  final bool canComplete;
  final DateTime? autoCompleteAt;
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
      completedAt: _time(j['completed_at']),
      autoClosed: j['auto_closed'] == true,
      canComplete: j['can_complete'] == true,
      autoCompleteAt: _time(j['auto_complete_at']),
      paidConfirmed: switch (j['paid_confirmed']) {
        final Map m when m['total'] is num && m['confirmed'] is num => (
          confirmed: (m['confirmed'] as num).toInt(),
          total: (m['total'] as num).toInt(),
        ),
        _ => null,
      },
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

// ---------------------------------------------------------------------------
// Slice 5a: cancel with tiers, money and attendance
// ---------------------------------------------------------------------------

/// One confirmed worker's line on the cancel sheet (first name and initial, the amount).
@immutable
class OwedLine {
  const OwedLine({required this.name, required this.amountInr});
  final String name;
  final int amountInr;
}

/// `get_job_cancel_preview`: what cancelling costs, read before the sheet
/// shows. The tier is held only to tell a change from one read to the next; it
/// is never written on a screen, in a log or a report.
@immutable
class JobCancelPreview {
  const JobCancelPreview({
    required this.tier,
    this.confirmedCount = 0,
    this.backupCount = 0,
    this.pendingCount = 0,
    this.percent = 0,
    this.baseInr = 0,
    this.isHourly = false,
    this.perWorkerInr = 0,
    this.totalInr = 0,
    this.capInr = 0,
    this.emergencyAvailable = true,
    this.willBlockPosting = false,
    this.loggedOnRecord = false,
    this.workers = const [],
  });

  final int tier;
  final int confirmedCount;
  final int backupCount;
  final int pendingCount;
  final int percent;
  final int baseInr;
  final bool isHourly;
  final int perWorkerInr;
  final int totalInr;
  final int capInr;

  /// False when this employer has used up the emergency reviews.
  final bool emergencyAvailable;
  final bool willBlockPosting;
  final bool loggedOnRecord;
  final List<OwedLine> workers;

  /// Money would be owed (tier 2 or 3 with someone confirmed).
  bool get owes => tier >= 2 && confirmedCount > 0 && totalInr > 0;

  static JobCancelPreview? fromJson(Object? raw) {
    final j = _map(raw);
    final tier = _int(j['tier']);
    if (j['ok'] != true || tier == null) return null;
    return JobCancelPreview(
      tier: tier,
      confirmedCount: _int(j['confirmed_count']) ?? 0,
      backupCount: _int(j['backup_count']) ?? 0,
      pendingCount: _int(j['pending_count']) ?? 0,
      percent: _int(j['percent']) ?? 0,
      baseInr: _int(j['base_inr']) ?? 0,
      isHourly: j['is_hourly'] == true,
      perWorkerInr: _int(j['per_worker_inr']) ?? 0,
      totalInr: _int(j['total_inr']) ?? 0,
      capInr: _int(j['cap_inr']) ?? 0,
      emergencyAvailable: j['emergency_available'] != false,
      willBlockPosting: j['will_block_posting'] == true,
      loggedOnRecord: j['logged_on_record'] == true,
      workers: [
        if (j['workers'] is List)
          for (final w in j['workers'] as List)
            if (w is Map && w['display_name'] is String)
              OwedLine(name: w['display_name'] as String, amountInr: _int(w['amount_inr']) ?? 0),
      ],
    );
  }
}

/// `cancel_job` answer.
@immutable
class CancelJobResult {
  const CancelJobResult({this.tier = 0, this.perWorkerInr = 0, this.underReview = false});
  final int tier;
  final int perWorkerInr;
  final bool underReview;

  static CancelJobResult fromJson(Object? raw) {
    final j = _map(raw);
    return CancelJobResult(
      tier: _int(j['tier']) ?? 0,
      perWorkerInr: _int(j['compensation_per_worker_inr']) ?? 0,
      underReview: j['under_review'] == true,
    );
  }
}

/// `unaccept_worker` answer.
@immutable
class UnacceptResult {
  const UnacceptResult({this.tier = 0, this.compensationInr = 0, this.underReview = false});
  final int tier;
  final int compensationInr;
  final bool underReview;

  static UnacceptResult fromJson(Object? raw) {
    final j = _map(raw);
    return UnacceptResult(
      tier: _int(j['tier']) ?? 0,
      compensationInr: _int(j['compensation_inr']) ?? 0,
      underReview: j['under_review'] == true,
    );
  }
}

/// One record in the worker's "Owed to you" list. No phone: the buttons ask
/// `get_contact` with [applicationId] only when tapped.
@immutable
class WorkerOwedItem {
  const WorkerOwedItem({
    required this.recordId,
    required this.applicationId,
    required this.jobTitle,
    required this.employerName,
    required this.state,
    this.jobStartAt,
    this.amountInr,
    this.createdAt,
    this.contactUntil,
    this.autoSettlesAt,
    this.contactAllowed = false,
    this.canSettle = false,
    this.settledAt,
  });

  final String recordId;
  final String applicationId;
  final String jobTitle;
  final String employerName;
  final CompState state;
  final DateTime? jobStartAt;

  /// Null while the cancel is under review.
  final int? amountInr;
  final DateTime? createdAt;
  final DateTime? contactUntil;
  final DateTime? autoSettlesAt;
  final bool contactAllowed;
  final bool canSettle;
  final DateTime? settledAt;

  static WorkerOwedItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final j = raw.cast<String, dynamic>();
    final id = j['record_id'];
    final app = j['application_id'];
    final state = CompState.parse(j['state']);
    if (id is! String || app is! String || state == null) return null;
    return WorkerOwedItem(
      recordId: id,
      applicationId: app,
      jobTitle: (j['job_title'] as String?) ?? '',
      employerName: (j['employer_name'] as String?) ?? '',
      state: state,
      jobStartAt: _time(j['job_start_at']),
      amountInr: _int(j['amount_inr']),
      createdAt: _time(j['created_at']),
      contactUntil: _time(j['contact_until']),
      autoSettlesAt: _time(j['auto_settles_at']),
      contactAllowed: j['contact_allowed'] == true,
      canSettle: j['can_settle'] == true,
      settledAt: _time(j['settled_at']),
    );
  }
}

@immutable
class WorkerOwed {
  const WorkerOwed({this.owedTotalInr = 0, this.owedCount = 0, this.items = const []});
  final int owedTotalInr;
  final int owedCount;
  final List<WorkerOwedItem> items;

  static WorkerOwed fromJson(Object? raw) {
    final j = _map(raw);
    return WorkerOwed(
      owedTotalInr: _int(j['owed_total_inr']) ?? 0,
      owedCount: _int(j['owed_count']) ?? 0,
      items: [
        if (j['items'] is List)
          for (final r in j['items'] as List) ?WorkerOwedItem.fromJson(r),
      ],
    );
  }
}

/// One record in the employer's "Pay your workers" list.
@immutable
class EmployerOwedItem {
  const EmployerOwedItem({
    required this.recordId,
    required this.applicationId,
    required this.jobId,
    required this.jobTitle,
    required this.workerName,
    required this.state,
    this.jobStartAt,
    this.amountInr,
    this.createdAt,
    this.contactUntil,
    this.autoSettlesAt,
    this.contactState = ContactState.none,
    this.canMarkPaid = false,
    this.settledAt,
  });

  final String recordId;
  final String applicationId;
  final String jobId;
  final String jobTitle;
  final String workerName;
  final CompState state;
  final DateTime? jobStartAt;
  final int? amountInr;
  final DateTime? createdAt;
  final DateTime? contactUntil;
  final DateTime? autoSettlesAt;
  final ContactState contactState;
  final bool canMarkPaid;
  final DateTime? settledAt;

  String get firstName => workerName.split(' ').first;

  static EmployerOwedItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final j = raw.cast<String, dynamic>();
    final id = j['record_id'];
    final app = j['application_id'];
    final state = CompState.parse(j['state']);
    if (id is! String || app is! String || state == null) return null;
    return EmployerOwedItem(
      recordId: id,
      applicationId: app,
      jobId: (j['job_id'] as String?) ?? '',
      jobTitle: (j['job_title'] as String?) ?? '',
      workerName: _text(j['worker_name']) ?? 'Worker',
      state: state,
      jobStartAt: _time(j['job_start_at']),
      amountInr: _int(j['amount_inr']),
      createdAt: _time(j['created_at']),
      contactUntil: _time(j['contact_until']),
      autoSettlesAt: _time(j['auto_settles_at']),
      contactState: ContactState.parse(j['contact_state']),
      canMarkPaid: j['can_mark_paid'] == true,
      settledAt: _time(j['settled_at']),
    );
  }
}

@immutable
class EmployerOwed {
  const EmployerOwed({
    this.owedTotalInr = 0,
    this.owedCount = 0,
    this.postingBlocked = false,
    this.flaggedReviewCount = 0,
    this.cancelsLate = false,
    this.items = const [],
  });

  final int owedTotalInr;
  final int owedCount;
  final bool postingBlocked;
  final int flaggedReviewCount;

  /// The band word only ("Cancels late"); never a count.
  final bool cancelsLate;
  final List<EmployerOwedItem> items;

  /// Records that still count in the total (owed, employer says paid).
  List<EmployerOwedItem> get open => [
    for (final i in items)
      if (i.state.isOpen) i,
  ];

  static EmployerOwed fromJson(Object? raw) {
    final j = _map(raw);
    return EmployerOwed(
      owedTotalInr: _int(j['owed_total_inr']) ?? 0,
      owedCount: _int(j['owed_count']) ?? 0,
      postingBlocked: j['posting_blocked'] == true,
      flaggedReviewCount: _int(j['flagged_review_count']) ?? 0,
      cancelsLate: j['cancels_late'] == true,
      items: [
        if (j['items'] is List)
          for (final r in j['items'] as List) ?EmployerOwedItem.fromJson(r),
      ],
    );
  }
}

/// `my_compensation`: the worker block always, the employer block when the
/// caller has an employer space. Held in memory only, never on disk.
@immutable
class MyCompensation {
  const MyCompensation({this.worker = const WorkerOwed(), this.employer, this.asOf});
  final WorkerOwed worker;
  final EmployerOwed? employer;
  final DateTime? asOf;

  static MyCompensation? fromJson(Object? raw) {
    if (raw is! Map || raw['ok'] != true) return null;
    return MyCompensation(
      worker: WorkerOwed.fromJson(raw['worker']),
      employer: raw['employer'] is Map ? EmployerOwed.fromJson(raw['employer']) : null,
      asOf: _time(raw['as_of']),
    );
  }
}

/// One mark sent to `complete_job`.
@immutable
class AttendanceEntry {
  const AttendanceEntry({required this.applicationId, required this.attended});
  final String applicationId;
  final bool attended;

  Map<String, dynamic> toJson() => {'application_id': applicationId, 'attended': attended};
}

// ---------------------------------------------------------------------------
// Slice 6 round 1: the paid note, ratings, disputes
// ---------------------------------------------------------------------------

/// The worker's own answer to "Did {place} pay you?". [none] is unanswered.
enum PaidState {
  none,
  yes,
  notYet;

  static PaidState? parse(Object? s) => switch (s) {
    'none' => none,
    'yes' => yes,
    'not_yet' => notYet,
    _ => null,
  };
}

/// The state of a worker's dispute of a No-show mark.
enum DisputeState {
  open,
  upheld,
  rejected,
  corrected;

  static DisputeState? parse(Object? s) => switch (s) {
    'open' => open,
    'upheld' => upheld,
    'rejected' => rejected,
    'corrected' => corrected,
    _ => null,
  };
}

/// The fixed reasons of a dispute (no free text exists).
enum DisputeReason {
  there('there'),
  sentAway('sent_away'),
  wrongPerson('wrong_person'),
  other('other');

  const DisputeReason(this.wire);
  final String wire;
}

/// One slot the caller can still rate (`pending_ratings`).
@immutable
class PendingRating {
  const PendingRating({required this.applicationId, required this.jobId, required this.workerSide, required this.partner, required this.jobTitle, required this.startAt, required this.rateUntil});
  final String applicationId;
  final String jobId;

  /// The caller rates as the worker (the partner is the employer label), else as the employer.
  final bool workerSide;
  final String partner;
  final String jobTitle;
  final DateTime startAt;
  final DateTime rateUntil;

  static PendingRating? fromJson(Object? raw) {
    final j = _map(raw);
    final app = j['application_id'];
    final job = j['job_id'];
    final start = _time(j['start_at']);
    final until = _time(j['rate_until']);
    if (app is! String || job is! String || start == null || until == null) return null;
    return PendingRating(
      applicationId: app,
      jobId: job,
      workerSide: j['role'] == 'worker',
      partner: (j['partner_label'] as String?) ?? '',
      jobTitle: (j['job_title'] as String?) ?? '',
      startAt: start,
      rateUntil: until,
    );
  }
}

/// One rating the caller received: stars, a tag word and the month. Never who or which job.
@immutable
class ReceivedRating {
  const ReceivedRating({required this.stars, this.tag, this.month});
  final int stars;
  final String? tag;

  /// `YYYY-MM`.
  final String? month;
}

/// `get_ratings`: the visible ratings the caller received.
@immutable
class RatingsView {
  const RatingsView({this.count = 0, this.avg, this.items = const []});
  final int count;
  final double? avg;
  final List<ReceivedRating> items;

  static RatingsView? fromJson(Object? raw) {
    if (raw is! Map || raw['ok'] != true || raw['items'] is! List) return null;
    return RatingsView(
      count: _int(raw['count']) ?? 0,
      avg: (raw['avg'] as num?)?.toDouble(),
      items: [
        for (final r in raw['items'] as List)
          if (r is Map && r['stars'] is num)
            ReceivedRating(stars: (r['stars'] as num).toInt(), tag: r['tag'] as String?, month: r['month'] as String?),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Slice 6 round 2: the worker's standing (`get_my_standing`)
// ---------------------------------------------------------------------------

/// The five named steps. Never a number (D13, D32 #4).
enum StandingStep {
  newWorker,
  good,
  low,
  limited,
  paused;

  static StandingStep? parse(Object? s) => switch (s) {
    'new' => newWorker,
    'good' => good,
    'low' => low,
    'limited' => limited,
    'paused' => paused,
    _ => null,
  };
}

/// A recent No-show the worker may still dispute (up to three).
@immutable
class DisputableSlot {
  const DisputableSlot({required this.applicationId, required this.jobTitle});
  final String applicationId;
  final String jobTitle;
}

/// `get_my_standing`: the step, the limits as yes or no, the rating, the plain lists. No score, no count, no threshold.
@immutable
class Standing {
  const Standing({
    required this.step,
    this.pausedUntil,
    this.oneActiveBooking = false,
    this.minNoticeHours,
    this.applicationsPaused = false,
    this.ratingAvg,
    this.ratingCount = 0,
    this.helps = const [],
    this.hurts = const [],
    this.noEffect = const [],
    this.disputable = const [],
  });

  final StandingStep step;
  final DateTime? pausedUntil;
  final bool oneActiveBooking;

  /// 24 while limited, else null.
  final int? minNoticeHours;
  final bool applicationsPaused;
  final double? ratingAvg;
  final int ratingCount;

  /// Fixed codes (see the screen for the words). Unknown codes are dropped.
  final List<String> helps;
  final List<String> hurts;
  final List<String> noEffect;
  final List<DisputableSlot> disputable;

  /// Only a step that has an effect on the worker shows a banner.
  bool get hasBanner => step == StandingStep.low || step == StandingStep.limited || step == StandingStep.paused;

  static const Standing unknown = Standing(step: StandingStep.good);

  static Standing? fromJson(Object? raw) {
    if (raw is! Map || raw['ok'] != true) return null;
    final step = StandingStep.parse(raw['step']);
    if (step == null) return null;
    final limits = _map(raw['limits']);
    final rating = _map(raw['rating']);
    final explain = _map(raw['explain']);
    List<String> codes(Object? v) => [for (final c in v is List ? v : const []) if (c is String) c];
    return Standing(
      step: step,
      pausedUntil: _time(raw['paused_until']),
      oneActiveBooking: limits['one_active_booking'] == true,
      minNoticeHours: _int(limits['min_notice_hours']),
      applicationsPaused: limits['applications_paused'] == true,
      ratingAvg: (rating['avg'] as num?)?.toDouble(),
      ratingCount: _int(rating['count']) ?? 0,
      helps: codes(explain['helps']),
      hurts: codes(explain['hurts']),
      noEffect: codes(explain['no_effect']),
      disputable: [
        for (final d in raw['disputable'] is List ? raw['disputable'] as List : const [])
          if (d is Map && d['application_id'] is String)
            DisputableSlot(applicationId: d['application_id'] as String, jobTitle: (d['job_title'] as String?) ?? ''),
      ].take(3).toList(),
    );
  }
}
