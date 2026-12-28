import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../identity/api_error.dart';
import '../identity/supabase_backend.dart' show mapSupabaseError;
import 'work_api.dart';
import 'work_models.dart';

/// Real [WorkApi]. Everything goes through the S4 functions; the app has no
/// direct read of `applications`.
class SupabaseWork implements WorkApi {
  SupabaseWork(this._client);

  final sb.SupabaseClient _client;

  Future<Object?> _rpc(String name, Map<String, dynamic> params) async {
    try {
      return await _client.rpc(name, params: params);
    } catch (e) {
      // The mapped error carries a code and a hint only; the original (which
      // could quote a value) is dropped.
      throw mapSupabaseError(e);
    }
  }

  T _need<T>(T? v) => v ?? (throw const ApiError(ApiErrorCode.unknown));

  @override
  Future<ApplyResult> apply(String jobId, List<ApplyNote> notes) async {
    final raw = await _rpc('apply_to_job', {
      'p_job_id': jobId,
      if (notes.isNotEmpty) 'p_message': [for (final n in notes) n.wire].join(','),
    });
    if (raw is! Map) throw const ApiError(ApiErrorCode.unknown);
    if (raw['ok'] == true) {
      return ApplyResult(applicationId: raw['application_id'] as String?, standbyOnly: raw['standby_only'] == true);
    }
    if (raw['code'] == 'MESSAGE_REJECTED') return const ApplyResult(messageRejected: true);
    throw const ApiError(ApiErrorCode.unknown);
  }

  @override
  Future<WithdrawResult> withdraw(String applicationId, {WorkerCancelReason? reason}) async {
    final raw = await _rpc('withdraw_application', {'p_application_id': applicationId, 'p_reason': ?reason?.wire});
    if (raw is! Map) throw const ApiError(ApiErrorCode.unknown);
    return WithdrawResult(
      cancelKind: raw['cancel_kind'] as String?,
      free: raw['free'] == true,
      excused: raw['excused'] == true,
    );
  }

  @override
  Future<CancelPreview> cancelPreview(String applicationId) async =>
      _need(CancelPreview.fromJson(await _rpc('get_cancel_preview', {'p_application_id': applicationId})));

  @override
  Future<void> confirmComing(String applicationId) async {
    await _rpc('confirm_attendance', {'p_application_id': applicationId});
  }

  @override
  Future<MyApplicationsPage> myApplications(MyBucket bucket, {int limit = 30, ListCursor? after}) async => _need(
    MyApplicationsPage.fromJson(
      await _rpc('my_applications', {
        'p_bucket': bucket.name,
        'p_limit': limit,
        if (after != null) ...{'p_after_at': after.at, 'p_after_id': after.id},
      }),
    ),
  );

  @override
  Future<DateTime?> remind(String applicationId) async {
    final raw = await _rpc('remind_worker', {'p_application_id': applicationId});
    final at = raw is Map ? raw['next_allowed_at'] : null;
    return at == null ? null : DateTime.tryParse('$at');
  }

  @override
  Future<void> confirmPaid(String applicationId) async {
    await _rpc('confirm_paid', {'p_application_id': applicationId});
  }

  @override
  Future<PaidState> paidNotYet(String applicationId) async {
    final raw = await _rpc('paid_not_yet', {'p_application_id': applicationId});
    return (raw is Map ? PaidState.parse(raw['paid_state']) : null) ?? PaidState.notYet;
  }

  @override
  Future<void> submitRating(String applicationId, int stars, {String? tag}) async {
    await _rpc('submit_rating', {'p_application_id': applicationId, 'p_stars': stars, 'p_tag': ?tag});
  }

  @override
  Future<List<PendingRating>> pendingRatings() async {
    final raw = await _rpc('pending_ratings', {});
    if (raw is! Map || raw['items'] is! List) throw const ApiError(ApiErrorCode.unknown);
    return [for (final r in raw['items'] as List) ?PendingRating.fromJson(r)];
  }

  @override
  Future<RatingsView> ratings(String role) async =>
      _need(RatingsView.fromJson(await _rpc('get_ratings', {'p_role': role})));

  @override
  Future<void> disputeAttendance(String applicationId, DisputeReason? reason) async {
    await _rpc('dispute_attendance', {'p_application_id': applicationId, 'p_reason': ?reason?.wire});
  }

  @override
  Future<Standing> standing() async => _need(Standing.fromJson(await _rpc('get_my_standing', {})));

  @override
  Future<Contact> contact(String applicationId) async =>
      _need(Contact.fromJson(await _rpc('get_contact', {'p_application_id': applicationId})));

  @override
  Future<JobPlace> jobPlace(String applicationId) async =>
      _need(JobPlace.fromJson(await _rpc('get_job_location', {'p_application_id': applicationId})));

  @override
  Future<ApplicantsPage> applicants(String jobId, ApplicantBucket bucket, {int limit = 30, ListCursor? after}) async =>
      _need(
        ApplicantsPage.fromJson(
          await _rpc('list_applicants', {
            'p_job_id': jobId,
            'p_status': bucket.name,
            'p_limit': limit,
            if (after != null) ...{'p_after_at': after.at, 'p_after_id': after.id},
          }),
        ),
      );

  @override
  Future<DecideOutcome> decide(String applicationId, {required bool accept}) async {
    final raw = await _rpc('decide_application', {
      'p_application_id': applicationId,
      'p_decision': accept ? 'accept' : 'reject',
    });
    final outcome = raw is Map ? raw['outcome'] : null;
    return _need(switch (outcome) {
      'confirmed' => DecideOutcome.confirmed,
      'backup' => DecideOutcome.backup,
      'rejected' => DecideOutcome.rejected,
      _ => null,
    });
  }

  @override
  Future<RemovePreview> removePreview(String applicationId) async =>
      _need(RemovePreview.fromJson(await _rpc('get_remove_preview', {'p_application_id': applicationId})));

  @override
  Future<UnacceptResult> unaccept(String applicationId, String reason, {String? preferredBackup}) async =>
      UnacceptResult.fromJson(
        await _rpc('unaccept_worker', {
          'p_application_id': applicationId,
          'p_reason': reason,
          'p_preferred_backup': ?preferredBackup,
        }),
      );

  @override
  Future<JobCancelPreview> jobCancelPreview(String jobId) async =>
      _need(JobCancelPreview.fromJson(await _rpc('get_job_cancel_preview', {'p_job_id': jobId})));

  @override
  Future<CancelJobResult> cancelJob(String jobId, String reason) async {
    final raw = await _rpc('cancel_job', {'p_job_id': jobId, 'p_reason_code': reason});
    if (raw is Map && raw['ok'] == false) {
      throw ApiError(raw['code'] == 'TEXT_REJECTED' ? ApiErrorCode.invalidText : ApiErrorCode.unknown);
    }
    return CancelJobResult.fromJson(raw);
  }

  @override
  Future<MyCompensation> myCompensation() async => _need(MyCompensation.fromJson(await _rpc('my_compensation', {})));

  @override
  Future<void> markCompensationPaid(String recordId) async {
    await _rpc('employer_mark_compensation_paid', {'p_record_id': recordId});
  }

  @override
  Future<void> confirmCompensationReceived(String recordId) async {
    await _rpc('confirm_compensation_received', {'p_record_id': recordId});
  }

  @override
  Future<void> completeJob(String jobId, List<AttendanceEntry> marks) async {
    await _rpc('complete_job', {
      'p_job_id': jobId,
      'p_attendance': [for (final m in marks) m.toJson()],
    });
  }

  @override
  Future<void> markAttendance(String applicationId, {required bool attended}) async {
    await _rpc('mark_attendance', {'p_application_id': applicationId, 'p_attended': attended});
  }
}
