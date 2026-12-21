import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../identity/api_error.dart';
import '../identity/supabase_backend.dart' show mapSupabaseError;
import 'safety_api.dart';

/// Real [SafetyApi] on the slice 7 round 1 functions.
class SupabaseSafety implements SafetyApi {
  SupabaseSafety(this._client);
  final sb.SupabaseClient _client;

  Future<Object?> _rpc(String name, Map<String, dynamic> params) async {
    try {
      return await _client.rpc(name, params: params);
    } catch (e) {
      // Code and hint only: the note the person typed is never echoed into an error.
      throw mapSupabaseError(e);
    }
  }

  @override
  Future<void> report(ReportTarget type, String targetId, ReportReason reason, {String? note}) async {
    final text = note?.trim();
    await _rpc('report_content', {
      'p_target_type': type == ReportTarget.job ? 'job' : 'user',
      'p_target_id': targetId,
      'p_reason': reason.wire,
      if (text != null && text.isNotEmpty) 'p_details': text.length > 300 ? text.substring(0, 300) : text,
    });
  }

  @override
  Future<BlockResult> block(String userId) async {
    final raw = await _rpc('block_user', {'p_user_id': userId});
    if (raw is! Map) throw const ApiError(ApiErrorCode.unknown);
    return BlockResult(changed: raw['changed'] != false, cancelled: (raw['cancelled'] as num?)?.toInt() ?? 0);
  }

  @override
  Future<void> unblock(String userId) async {
    await _rpc('unblock_user', {'p_user_id': userId});
  }

  @override
  Future<List<BlockedPerson>> blocks() async {
    final raw = await _rpc('list_blocks', {});
    if (raw is! Map || raw['items'] is! List) throw const ApiError(ApiErrorCode.unknown);
    return [for (final r in raw['items'] as List) ?BlockedPerson.fromJson(r)];
  }
}
