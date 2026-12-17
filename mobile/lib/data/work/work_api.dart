import 'work_models.dart';

/// Applying, deciding, bookings and contact, for both spaces. Implemented on
/// Supabase in the app and by a fake in widget tests. All methods throw
/// `ApiError`; the app branches on codes, never on server text.
abstract interface class WorkApi {
  /// `apply_to_job` with note codes only (no free text exists).
  Future<ApplyResult> apply(String jobId, List<ApplyNote> notes);

  /// `withdraw_application`: withdraw, leave standby or cancel a booking.
  /// [reason] is passed for a booking cancel only; the server stores it only then.
  Future<WithdrawResult> withdraw(String applicationId, {WorkerCancelReason? reason});

  Future<CancelPreview> cancelPreview(String applicationId);

  /// `confirm_attendance` ("Yes, I'm coming").
  Future<void> confirmComing(String applicationId);

  Future<MyApplicationsPage> myApplications(MyBucket bucket, {int limit = 30, ListCursor? after});

  /// `remind_worker` (the employer's Remind). Answers when the next one is allowed.
  Future<DateTime?> remind(String applicationId);

  /// `get_contact`. Call ONLY from a Call or WhatsApp tap: each call writes an audit row.
  Future<Contact> contact(String applicationId);

  /// `get_job_location`, for a confirmed worker.
  Future<JobPlace> jobPlace(String applicationId);

  Future<ApplicantsPage> applicants(String jobId, ApplicantBucket bucket, {int limit = 30, ListCursor? after});

  Future<DecideOutcome> decide(String applicationId, {required bool accept});

  Future<RemovePreview> removePreview(String applicationId);

  /// `unaccept_worker`. [reason] is a code; `unconfirmed` is the swap.
  Future<UnacceptResult> unaccept(String applicationId, String reason, {String? preferredBackup});

  /// `get_job_cancel_preview`: the tier, the exact amounts and the counts. The
  /// cancel button stays off until this has loaded.
  Future<JobCancelPreview> jobCancelPreview(String jobId);

  /// `cancel_job` with a reason code only.
  Future<CancelJobResult> cancelJob(String jobId, String reason);

  /// `my_compensation`: the lists behind E15, E16 and K15. Never cached.
  Future<MyCompensation> myCompensation();

  /// `employer_mark_compensation_paid` ("I paid").
  Future<void> markCompensationPaid(String recordId);

  /// `confirm_compensation_received` ("I received it").
  Future<void> confirmCompensationReceived(String recordId);

  /// `complete_job`: every confirmed worker's mark in one call.
  Future<void> completeJob(String jobId, List<AttendanceEntry> marks);

  /// `mark_attendance`: one correction inside the 48 hour window.
  Future<void> markAttendance(String applicationId, {required bool attended});
}
