import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../identity/api_error.dart';
import '../identity/supabase_backend.dart' show mapSupabaseError;
import 'alert_models.dart';
import 'alerts_api.dart';

/// Real [AlertsApi]. The functions are the 5b-1 contract in SLICE0_LOG.
class SupabaseAlerts implements AlertsApi {
  SupabaseAlerts(this._client);

  final sb.SupabaseClient _client;

  Future<Object?> _rpc(String name, Map<String, dynamic> params) async {
    try {
      return await _client.rpc(name, params: params);
    } catch (e) {
      // The mapped error carries a code and a hint only. A device token could
      // appear in the original, so it is dropped.
      throw mapSupabaseError(e);
    }
  }

  T _need<T>(T? v) => v ?? (throw const ApiError(ApiErrorCode.unknown));

  @override
  Future<AlertsPage> list(AlertSpace space, {int limit = 30, AlertCursor? after}) async => _need(
    AlertsPage.fromJson(
      await _rpc('list_notifications', {
        'p_limit': limit,
        'p_space': space.wire,
        if (after != null) ...{'p_before': after.before, 'p_before_id': after.beforeId},
      }),
    ),
  );

  @override
  Future<UnreadCounts> unread() async => _need(UnreadCounts.fromJson(await _rpc('unread_count', {})));

  @override
  Future<void> markRead(List<String> ids) async {
    if (ids.isEmpty) return;
    for (var i = 0; i < ids.length; i += 100) {
      await _rpc('mark_notifications_read', {'p_ids': ids.sublist(i, i + 100 > ids.length ? ids.length : i + 100)});
    }
  }

  @override
  Future<void> markAllRead(AlertSpace space, DateTime upTo) async {
    await _rpc('mark_notifications_read', {'p_up_to': upTo.toUtc().toIso8601String(), 'p_space': space.wire});
  }

  @override
  Future<void> delete(List<String> ids) async {
    if (ids.isEmpty) return;
    for (var i = 0; i < ids.length; i += 100) {
      await _rpc('delete_notifications', {'p_ids': ids.sublist(i, i + 100 > ids.length ? ids.length : i + 100)});
    }
  }

  @override
  Future<RescueState> rescue({int limit = 20}) async => _need(RescueState.fromJson(await _rpc('rescue_jobs', {'p_limit': limit})));

  @override
  Future<void> hideRescue(bool hidden) async {
    await _rpc('hide_rescue', {'p_hidden': hidden});
  }

  @override
  Future<bool> registerDevice(String token, {required String platform, String? appVersion, bool? showDetails}) async {
    final raw = await _rpc('register_device', {
      'p_token': token,
      'p_platform': platform,
      'p_app_version': ?appVersion,
      'p_show_details': ?showDetails,
    });
    return raw is Map ? raw['show_details'] != false : true;
  }

  @override
  Future<void> unregisterDevice(String token) async {
    await _rpc('unregister_device', {'p_token': token});
  }
}
