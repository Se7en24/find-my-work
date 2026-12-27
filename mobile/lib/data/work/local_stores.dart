import 'dart:convert';
import 'dart:io';

import 'work_models.dart';

/// The saved My Jobs list (S4-Q27): job fields and status words only, for at
/// most 24 hours, cleared at log out and when the account changes.
class SavedJobs {
  const SavedJobs({required this.savedAt, required this.items, required this.counts});
  final DateTime savedAt;
  final List<MyApplication> items;
  final Map<MyBucket, int> counts;
}

abstract interface class MyJobsCache {
  Future<SavedJobs?> read(String userId);
  Future<void> write(String userId, SavedJobs jobs);
  Future<void> clear();
}

class NoMyJobsCache implements MyJobsCache {
  const NoMyJobsCache();

  @override
  Future<SavedJobs?> read(String userId) async => null;

  @override
  Future<void> write(String userId, SavedJobs jobs) async {}

  @override
  Future<void> clear() async {}
}

class FileMyJobsCache implements MyJobsCache {
  FileMyJobsCache(this._file);
  final File _file;

  @override
  Future<SavedJobs?> read(String userId) async {
    try {
      if (!await _file.exists()) return null;
      final j = jsonDecode(await _file.readAsString());
      if (j is! Map || j['user'] != userId) return null;
      final savedAt = DateTime.tryParse((j['saved_at'] as String?) ?? '');
      if (savedAt == null) return null;
      final counts = (j['counts'] as Map?) ?? const {};
      return SavedJobs(
        savedAt: savedAt,
        items: [for (final r in (j['items'] as List? ?? const [])) ?MyApplication.fromJson(r)],
        counts: {for (final b in MyBucket.values) b: (counts[b.name] as num?)?.toInt() ?? 0},
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String userId, SavedJobs jobs) async {
    try {
      await _file.parent.create(recursive: true);
      await _file.writeAsString(
        jsonEncode({
          'user': userId,
          'saved_at': jobs.savedAt.toUtc().toIso8601String(),
          'counts': {for (final e in jobs.counts.entries) e.key.name: e.value},
          'items': [for (final i in jobs.items) i.toCacheJson()],
        }),
      );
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

/// Small "already seen" marks kept on the phone, per user (the first-time pay
/// line, the first view of a confirmed booking). Holds ids and words only.
abstract interface class SeenFlags {
  Future<bool> seen(String userId, String key);
  Future<void> mark(String userId, String key);

  /// Forgets every mark (log out, account closed: security review L-7).
  Future<void> clear();
}

class MemorySeenFlags implements SeenFlags {
  final Set<String> _set = {};

  @override
  Future<bool> seen(String userId, String key) async => _set.contains('$userId|$key');

  @override
  Future<void> mark(String userId, String key) async => _set.add('$userId|$key');

  @override
  Future<void> clear() async => _set.clear();
}

class FileSeenFlags implements SeenFlags {
  FileSeenFlags(this._file);
  final File _file;

  Future<Set<String>> _load() async {
    try {
      if (!await _file.exists()) return {};
      return {...(await _file.readAsLines())};
    } catch (_) {
      return {};
    }
  }

  @override
  Future<bool> seen(String userId, String key) async => (await _load()).contains('$userId|$key');

  @override
  Future<void> mark(String userId, String key) async {
    try {
      final all = await _load()..add('$userId|$key');
      await _file.parent.create(recursive: true);
      await _file.writeAsString(all.join('\n'));
    } catch (_) {}
  }

  @override
  Future<void> clear() async {
    try {
      if (await _file.exists()) await _file.delete();
    } catch (_) {}
  }
}
