import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../identity/api_error.dart';
import '../identity/supabase_backend.dart' show mapSupabaseError;
import 'account_api.dart';

/// Real [AccountApi] on the slice 7 round 2 functions.
class SupabaseAccount implements AccountApi {
  SupabaseAccount(this._client);
  final sb.SupabaseClient _client;

  Future<Map<String, dynamic>> _rpc(String name) async {
    try {
      final r = await _client.rpc(name);
      if (r is! Map) throw const ApiError(ApiErrorCode.unknown);
      return r.cast<String, dynamic>();
    } catch (e) {
      throw mapSupabaseError(e);
    }
  }

  @override
  Future<DeletionPreview> preview() async => DeletionPreview.fromJson(await _rpc('get_deletion_preview'));

  @override
  Future<DeletionStatus> requestDeletion() async => DeletionStatus.fromJson(await _rpc('request_account_deletion'));

  @override
  Future<void> cancelDeletion() async {
    await _rpc('cancel_account_deletion');
  }

  @override
  Future<DeletionStatus> status() async => DeletionStatus.fromJson(await _rpc('get_deletion_status'));
}
