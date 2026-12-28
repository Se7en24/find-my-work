import 'alert_models.dart';

/// The Alerts centre and the device registration, for both spaces. Implemented
/// on Supabase in the app and by a fake in tests. Every method throws `ApiError`.
abstract interface class AlertsApi {
  /// `list_notifications` for one space, newest first, 30 a page.
  Future<AlertsPage> list(AlertSpace space, {int limit = 30, AlertCursor? after});

  /// `unread_count`: both spaces in one call.
  Future<UnreadCounts> unread();

  /// `mark_notifications_read` for these ids (at most 100).
  Future<void> markRead(List<String> ids);

  /// `mark_notifications_read` for every row of one space up to now.
  Future<void> markAllRead(AlertSpace space, DateTime upTo);

  /// `delete_notifications` (own rows only).
  Future<void> delete(List<String> ids);

  /// `rescue_jobs`: the open same-day window and its jobs.
  Future<RescueState> rescue({int limit = 20});

  /// `hide_rescue`: hides or shows the open same-day window on the server.
  Future<void> hideRescue(bool hidden);

  /// `register_device`. The token is never logged or returned. Answers the
  /// stored "show job details" setting.
  Future<bool> registerDevice(String token, {required String platform, String? appVersion, bool? showDetails});

  /// `unregister_device`: removes only this person's row for the token.
  Future<void> unregisterDevice(String token);
}
