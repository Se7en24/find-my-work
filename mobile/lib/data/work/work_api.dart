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

  /// `confirm_paid` ("Yes, I was paid"; final).
  Future<void> confirmPaid(String applicationId);

  /// `paid_not_yet`: answers the state now held (a Yes is never downgraded).
  Future<PaidState> paidNotYet(String applicationId);

  /// `submit_rating`: 1 to 5 stars and at most one positive tag slug (4 and 5 stars only). Never queued.
  Future<void> submitRating(String applicationId, int stars, {String? tag});

  /// `pending_ratings`: the slots the caller can still rate.
  Future<List<PendingRating>> pendingRatings();

  /// `get_ratings`: what the caller received, as the worker (`worker`) or the employer (`employer`).
  Future<RatingsView> ratings(String role);

  /// `dispute_attendance`: once per slot, a fixed reason code or none.
  Future<void> disputeAttendance(String applicationId, DisputeReason? reason);

  /// `get_my_standing`: the worker's own step and what it means (worker space only).
  Future<Standing> standing();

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
