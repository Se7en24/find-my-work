import 'dart:convert';
import 'dart:io';

import 'feed_models.dart';

/// The saved first page of the feed (UX 2.18.2, S3-60 and S3-61).
class CachedFeed {
  const CachedFeed({required this.savedAt, required this.rows, this.farther = const []});
  final DateTime savedAt;
  final List<FeedJob> rows;
  final List<FeedJob> farther;
}

/// Where the last complete first page is kept. Holds only the allow-listed
/// keys, never coordinates, never a cursor value finer than the band, and is
/// cleared at log out and when the account changes.
abstract interface class FeedCache {
  Future<CachedFeed?> read({required String userId, required String key});
  Future<void> write({required String userId, required String key, required CachedFeed page});
  Future<void> clear();
}

/// Keeps nothing (the default until main() supplies the file cache).
class NoFeedCache implements FeedCache {
  const NoFeedCache();

  @override
  Future<CachedFeed?> read({required String userId, required String key}) async => null;

  @override
  Future<void> write({required String userId, required String key, required CachedFeed page}) async {}

  @override
  Future<void> clear() async {}
}

/// File in the app's private cache folder. The system may delete it at any
/// time, which only means the next start shows a skeleton.
class FileFeedCache implements FeedCache {
  FileFeedCache(this._file);

  final File _file;
  static const int _maxEntries = 6;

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
  Future<CachedFeed?> read({required String userId, required String key}) async {
    try {
      final all = await _load();
      if (all['user'] != userId) return null;
      final entry = (all['entries'] as Map?)?[key];
      if (entry is! Map) return null;
      final savedAt = DateTime.tryParse((entry['saved_at'] as String?) ?? '');
      if (savedAt == null) return null;
      List<FeedJob> rows(Object? v) => [
        if (v is List)
          for (final r in v) ?FeedJob.fromJson(r),
      ];
      return CachedFeed(savedAt: savedAt, rows: rows(entry['rows']), farther: rows(entry['farther']));
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write({required String userId, required String key, required CachedFeed page}) async {
    try {
      final all = await _load();
      final entries = all['user'] == userId
          ? ((all['entries'] as Map?)?.cast<String, dynamic>() ?? {})
          : <String, dynamic>{};
      entries.remove(key);
      entries[key] = {
        'saved_at': page.savedAt.toUtc().toIso8601String(),
        'rows': [for (final r in page.rows) r.toCacheJson()],
        'farther': [for (final r in page.farther) r.toCacheJson()],
      };
      while (entries.length > _maxEntries) {
        entries.remove(entries.keys.first);
      }
      await _file.parent.create(recursive: true);
      await _file.writeAsString(jsonEncode({'user': userId, 'entries': entries}));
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
