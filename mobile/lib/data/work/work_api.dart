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

  /// `get_contact`. Call ONLY from a Call or WhatsApp tap: each call writes an audit row.
  Future<Contact> contact(String applicationId);

  /// `get_job_location`, for a confirmed worker.
  Future<JobPlace> jobPlace(String applicationId);

  Future<ApplicantsPage> applicants(String jobId, ApplicantBucket bucket, {int limit = 30, ListCursor? after});

  Future<DecideOutcome> decide(String applicationId, {required bool accept});

  Future<RemovePreview> removePreview(String applicationId);

  /// `unaccept_worker`. [reason] is a code; `unconfirmed` is the swap.
  Future<void> unaccept(String applicationId, String reason, {String? preferredBackup});
}
