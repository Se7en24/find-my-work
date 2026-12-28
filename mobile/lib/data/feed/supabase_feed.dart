import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../identity/api_error.dart';
import '../identity/supabase_backend.dart' show mapSupabaseError;
import 'feed_api.dart';
import 'feed_models.dart';

/// Real [FeedApi] on top of supabase_flutter. Reads go through the two
/// functions only; the category names are a plain select of granted columns.
class SupabaseFeed implements FeedApi {
  SupabaseFeed(this._client);

  final sb.SupabaseClient _client;

  @override
  Future<List<FeedJob>> nearbyJobs(FeedQuery query) async {
    final Object? raw;
    try {
      raw = await _client.rpc('nearby_jobs', params: query.toParams());
    } catch (e) {
      throw mapSupabaseError(e);
    }
    return parseFeedResponse(raw);
  }

  @override
  Future<JobDetail> getJob(String jobId, {required int areaId}) async {
    final Object? raw;
    try {
      raw = await _client.rpc('get_job', params: {'p_job_id': jobId, 'p_area_id': areaId});
    } catch (e) {
      throw mapSupabaseError(e);
    }
    return parseDetailResponse(raw);
  }

  @override
  Future<void> setSeekerArea(int areaId) async {
    try {
      await _client.rpc('set_seeker_area', params: {'p_area_id': areaId});
    } catch (e) {
      throw mapSupabaseError(e);
    }
  }

  @override
  Future<List<FeedCategory>> categories() async {
    try {
      final rows = await _client
          .from('categories')
          .select('slug,label_en,sort_order')
          .order('sort_order', ascending: true);
      return [
        for (final r in rows)
          if (r['slug'] is String) FeedCategory(slug: r['slug'] as String, labelEn: (r['label_en'] as String?) ?? ''),
      ];
    } catch (e) {
      throw mapSupabaseError(e);
    }
  }
}

/// Reads the `nearby_jobs` answer (a list). A malformed answer is an error, a
/// malformed single row is dropped. Exposed for tests.
List<FeedJob> parseFeedResponse(Object? raw) {
  if (raw is! List) throw const ApiError(ApiErrorCode.unknown);
  return [for (final r in raw) ?FeedJob.fromJson(r)];
}

/// Reads the `get_job` answer (one object). Exposed for tests.
JobDetail parseDetailResponse(Object? raw) {
  final d = JobDetail.fromJson(raw);
  if (d == null) throw const ApiError(ApiErrorCode.unknown);
  return d;
}
