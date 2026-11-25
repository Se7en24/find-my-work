import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../identity/api_error.dart';
import '../identity/supabase_backend.dart' show mapSupabaseError;
import 'employer_jobs_api.dart';
import 'job_models.dart';

/// Real [EmployerJobsApi] on top of supabase_flutter. Writes go through the
/// two RPCs only; the two reads are plain selects of granted columns.
class SupabaseEmployerJobs implements EmployerJobsApi {
  SupabaseEmployerJobs(this._client);

  final sb.SupabaseClient _client;

  @override
  Future<PostResult> postJob(PostRequest request, {required String clientRequestId}) async {
    final Object? raw;
    try {
      raw = await _client.rpc(
        'post_job',
        params: {'p_job': request.toJson(), 'p_client_request_id': clientRequestId},
      );
    } catch (e) {
      throw mapSupabaseError(e);
    }
    return parsePostJobResponse(raw);
  }

  @override
  Future<void> cancelJob(String jobId, CancelReason reason) async {
    final Object? raw;
    try {
      raw = await _client.rpc('cancel_job', params: {'p_job_id': jobId, 'p_reason_code': reason.wire});
    } catch (e) {
      throw mapSupabaseError(e);
    }
    if (raw is Map && raw['ok'] == false) {
      throw ApiError(raw['code'] == 'TEXT_REJECTED' ? ApiErrorCode.invalidText : ApiErrorCode.unknown);
    }
  }

  @override
  Future<List<MyPost>> myPosts() async {
    try {
      // The jobs policy also lets an onboarded user read other employers' live jobs, so ask for mine only.
      final uid = _client.auth.currentUser?.id;
      if (uid == null) throw const ApiError(ApiErrorCode.unauthorized);
      final rows = await _client
          .from('jobs')
          .select(MyPost.selectColumns)
          .eq('employer_id', uid)
          .order('created_at', ascending: false)
          .limit(100);
      return [
        for (final r in rows) ?MyPost.fromRow((r as Map).cast<String, dynamic>()),
      ];
    } catch (e) {
      throw mapSupabaseError(e);
    }
  }

  @override
  Future<List<PostCategory>> categories() async {
    try {
      final rows = await _client.from('categories').select('slug,label_en,sort_order').order('sort_order', ascending: true);
      return [
        for (final r in rows)
          PostCategory(
            slug: r['slug'] as String,
            labelEn: (r['label_en'] as String?) ?? '',
            sortOrder: (r['sort_order'] as num?)?.toInt() ?? 0,
          ),
      ];
    } catch (e) {
      throw mapSupabaseError(e);
    }
  }
}

/// Reads the `post_job` answer. Exposed for tests.
PostResult parsePostJobResponse(Object? raw) {
  if (raw is! Map) throw const ApiError(ApiErrorCode.unknown);
  final r = raw.cast<String, dynamic>();
  if (r['ok'] == true) {
    final job = r['job_id'] as String?;
    if (job == null) throw const ApiError(ApiErrorCode.unknown);
    return PostResult.posted(
      jobId: job,
      moderation: r['moderation'] == 'held' ? Moderation.held : Moderation.clear,
      backupCount: (r['backup_count'] as num?)?.toInt() ?? 0,
      locationExposure: r['location_exposure'] as String? ?? 'approx',
      warnings: ((r['warnings'] as List?) ?? const []).whereType<String>().toList(),
      replayed: r['replayed'] == true,
    );
  }
  return switch (r['code']) {
    'POLICY' => const PostResult.blocked(),
    'TEXT_REJECTED' => const PostResult.textRejected(),
    _ => throw const ApiError(ApiErrorCode.unknown),
  };
}
