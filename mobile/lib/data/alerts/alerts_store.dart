import 'dart:convert';
import 'dart:io';

import 'alert_models.dart';

/// The last page of one space's Alerts, so the tab opens at once offline.
/// Ids, type words, numbers and times only (the server sends nothing else).
/// Cleared at log out; a different user never reads it.
class SavedAlerts {
  const SavedAlerts({required this.savedAt, required this.items, this.hasMore = false, this.next});
  final DateTime savedAt;
  final List<AlertEntry> items;
  final bool hasMore;
  final AlertCursor? next;
}

abstract interface class AlertsCache {
  Future<SavedAlerts?> read(String userId, AlertSpace space);
  Future<void> write(String userId, AlertSpace space, SavedAlerts saved);
  Future<void> clear();
}

class NoAlertsCache implements AlertsCache {
  const NoAlertsCache();
  @override
  Future<SavedAlerts?> read(String userId, AlertSpace space) async => null;
  @override
  Future<void> write(String userId, AlertSpace space, SavedAlerts saved) async {}
  @override
  Future<void> clear() async {}
}

class MemoryAlertsCache implements AlertsCache {
  final Map<String, SavedAlerts> _data = {};
  @override
  Future<SavedAlerts?> read(String userId, AlertSpace space) async => _data['$userId|${space.wire}'];
  @override
  Future<void> write(String userId, AlertSpace space, SavedAlerts saved) async => _data['$userId|${space.wire}'] = saved;
  @override
  Future<void> clear() async => _data.clear();
}

class FileAlertsCache implements AlertsCache {
  FileAlertsCache(this._file);
  final File _file;

  Future<Map<String, dynamic>> _load() async {
    try {
      if (!await _file.exists()) return {};
      final j = jsonDecode(await _file.readAsString());
      return j is Map ? j.cast<String, dynamic>() : {};
    } catch (_) {
      return {};
    }
  }

  @override
  Future<SavedAlerts?> read(String userId, AlertSpace space) async {
    final all = await _load();
    final e = all['$userId|${space.wire}'];
    if (e is! Map) return null;
    final savedAt = DateTime.tryParse('${e['saved_at']}');
    if (savedAt == null || e['items'] is! List) return null;
    final before = e['next_before'];
    final beforeId = e['next_before_id'];
    return SavedAlerts(
      savedAt: savedAt,
      items: [for (final r in e['items'] as List) ?AlertEntry.fromJson(r)],
      hasMore: e['has_more'] == true,
      next: before is String && beforeId is String ? AlertCursor(before, beforeId) : null,
    );
  }

  @override
  Future<void> write(String userId, AlertSpace space, SavedAlerts saved) async {
    try {
      final all = await _load();
      // One user at a time on a phone: another user's entries are dropped.
      all.removeWhere((k, _) => !k.startsWith('$userId|'));
      all['$userId|${space.wire}'] = {
        'saved_at': saved.savedAt.toUtc().toIso8601String(),
        'has_more': saved.hasMore,
        'next_before': saved.next?.before,
        'next_before_id': saved.next?.beforeId,
        'items': [for (final i in saved.items) i.toJson()],
      };
      await _file.parent.create(recursive: true);
      await _file.writeAsString(jsonEncode(all));
    } catch (_) {
      // A cache that cannot be written is only a missed shortcut.
    }
  }

  @override
  Future<void> clear() async {
    try {
      if (await _file.exists()) await _file.delete();
    } catch (_) {}
  }
}

/// Small per-person settings kept on the phone: the "Show job details" switch,
/// how many times the permission sheet was shown, the battery sheet seen, the
/// banner hidden until, the hidden rescue day. Words and numbers only.
abstract interface class AlertPrefs {
  Future<Object?> get(String userId, String key);
  Future<void> set(String userId, String key, Object? value);

  /// Forgets every setting (log out, account closed: security review L-7).
  Future<void> clear();
}

class MemoryAlertPrefs implements AlertPrefs {
  final Map<String, Object?> _data = {};
  @override
  Future<Object?> get(String userId, String key) async => _data['$userId|$key'];
  @override
  Future<void> set(String userId, String key, Object? value) async {
    if (value == null) {
      _data.remove('$userId|$key');
    } else {
      _data['$userId|$key'] = value;
    }
  }

  @override
  Future<void> clear() async => _data.clear();
}

class FileAlertPrefs implements AlertPrefs {
  FileAlertPrefs(this._file);
  final File _file;

  Future<Map<String, dynamic>> _load() async {
    try {
      if (!await _file.exists()) return {};
      final j = jsonDecode(await _file.readAsString());
      return j is Map ? j.cast<String, dynamic>() : {};
    } catch (_) {
      return {};
    }
  }

  @override
  Future<Object?> get(String userId, String key) async => (await _load())['$userId|$key'];

  @override
  Future<void> set(String userId, String key, Object? value) async {
    try {
      final all = await _load();
      if (value == null) {
        all.remove('$userId|$key');
      } else {
        all['$userId|$key'] = value;
      }
      await _file.parent.create(recursive: true);
      await _file.writeAsString(jsonEncode(all));
    } catch (_) {}
  }

  @override
  Future<void> clear() async {
    try {
      if (await _file.exists()) await _file.delete();
    } catch (_) {}
  }
}
