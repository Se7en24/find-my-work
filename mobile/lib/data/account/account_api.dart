import 'package:flutter/foundation.dart';

/// What deleting would do to one booking of a worker (`cancel_effect`).
enum CancelEffect {
  none,
  early,
  late;

  static CancelEffect parse(String? s) => switch (s) {
    'early' => CancelEffect.early,
    'late' => CancelEffect.late,
    _ => CancelEffect.none,
  };
}

@immutable
class DeletionBooking {
  const DeletionBooking({required this.applicationId, required this.jobTitle, required this.startAt, required this.effect});

  final String applicationId;
  final String jobTitle;
  final DateTime? startAt;
  final CancelEffect effect;

  static DeletionBooking? fromJson(Object? j) {
    if (j is! Map) return null;
    return DeletionBooking(
      applicationId: j['application_id'] as String? ?? '',
      jobTitle: j['job_title'] as String? ?? '',
      startAt: DateTime.tryParse(j['start_at'] as String? ?? '')?.toLocal(),
      effect: CancelEffect.parse(j['cancel_effect'] as String?),
    );
  }
}

/// One job of an employer that has confirmed workers: [tier] is the D15 cancel tier (0 to 3) and
/// [compensationInr] the total over all confirmed workers.
@immutable
class DeletionJob {
  const DeletionJob({
    required this.jobId,
    required this.jobTitle,
    required this.startAt,
    required this.confirmedWorkers,
    required this.tier,
    required this.compensationInr,
  });

  final String jobId;
  final String jobTitle;
  final DateTime? startAt;
  final int confirmedWorkers;
  final int tier;
  final int compensationInr;

  static DeletionJob? fromJson(Object? j) {
    if (j is! Map) return null;
    return DeletionJob(
      jobId: j['job_id'] as String? ?? '',
      jobTitle: j['job_title'] as String? ?? '',
      startAt: DateTime.tryParse(j['start_at'] as String? ?? '')?.toLocal(),
      confirmedWorkers: (j['confirmed_workers'] as num?)?.toInt() ?? 0,
      tier: (j['tier'] as num?)?.toInt() ?? 0,
      compensationInr: (j['compensation_inr'] as num?)?.toInt() ?? 0,
    );
  }
}

/// `get_deletion_preview`: what Step 1 shows. Nothing here is kept after the screen closes.
@immutable
class DeletionPreview {
  const DeletionPreview({
    required this.blockedByCompensation,
    required this.workerBookings,
    required this.employerJobs,
    required this.graceDays,
    required this.workerOwed,
  });

  final bool blockedByCompensation;
  final List<DeletionBooking> workerBookings;
  final List<DeletionJob> employerJobs;
  final int graceDays;

  /// Money this person is owed as a worker (stays on record after deleting).
  final int workerOwed;

  int get activeCount => workerBookings.length + employerJobs.length;

  /// What an employer would owe in total if the account closed now.
  int get employerOwes => employerJobs.fold(0, (a, j) => a + j.compensationInr);

  factory DeletionPreview.fromJson(Map<String, dynamic> j) => DeletionPreview(
    blockedByCompensation: j['blocked_by_compensation'] == true,
    workerBookings: [
      for (final r in (j['worker_bookings'] as List? ?? const [])) ?DeletionBooking.fromJson(r),
    ],
    employerJobs: [for (final r in (j['employer_jobs'] as List? ?? const [])) ?DeletionJob.fromJson(r)],
    graceDays: (j['grace_days'] as num?)?.toInt() ?? 7,
    workerOwed: (j['worker_owed'] as num?)?.toInt() ?? 0,
  );
}

/// `request_account_deletion` and `get_deletion_status`: when the details will be erased.
@immutable
class DeletionStatus {
  const DeletionStatus({required this.status, this.requestedAt, this.purgeAt});

  final String status;
  final DateTime? requestedAt;
  final DateTime? purgeAt;

  bool get closing => status == 'pending_deletion';

  factory DeletionStatus.fromJson(Map<String, dynamic> j) => DeletionStatus(
    status: j['status'] as String? ?? '',
    requestedAt: DateTime.tryParse(j['requested_at'] as String? ?? '')?.toLocal(),
    purgeAt: DateTime.tryParse(j['purge_at'] as String? ?? '')?.toLocal(),
  );
}

/// The slice 7 round 2 account calls. Throws `ApiError` on failure. The fresh code is checked by the
/// server from the login token (it must be under 5 minutes old), so no code is ever sent here.
abstract interface class AccountApi {
  Future<DeletionPreview> preview();

  /// `request_account_deletion`. Throws `reauthRequired` (the code is too old), `compensationOwed`.
  Future<DeletionStatus> requestDeletion();

  /// `cancel_account_deletion` ("Keep my account").
  Future<void> cancelDeletion();

  Future<DeletionStatus> status();
}
