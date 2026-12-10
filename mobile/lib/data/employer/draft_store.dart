import 'dart:convert';
import 'dart:io';

/// The one post draft kept on the phone (UX approval 3.3): for one user, saved
/// with its time so it can expire after 7 days, cleared at log out.
class SavedDraft {
  const SavedDraft({required this.savedAt, required this.data});
  final DateTime savedAt;
  final Map<String, dynamic> data;
}

abstract interface class PostDraftStore {
  Future<SavedDraft?> read(String userId);
  Future<void> write(String userId, SavedDraft draft);
  Future<void> clear();
}

class NoPostDraftStore implements PostDraftStore {
  const NoPostDraftStore();

  @override
  Future<SavedDraft?> read(String userId) async => null;

  @override
  Future<void> write(String userId, SavedDraft draft) async {}

  @override
  Future<void> clear() async {}
}

class FilePostDraftStore implements PostDraftStore {
  FilePostDraftStore(this._file);
  final File _file;

  @override
  Future<SavedDraft?> read(String userId) async {
    try {
      if (!await _file.exists()) return null;
      final j = jsonDecode(await _file.readAsString());
      if (j is! Map || j['user'] != userId || j['draft'] is! Map) return null;
      final savedAt = DateTime.tryParse((j['saved_at'] as String?) ?? '');
      if (savedAt == null) return null;
      return SavedDraft(savedAt: savedAt, data: (j['draft'] as Map).cast<String, dynamic>());
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write(String userId, SavedDraft draft) async {
    try {
      await _file.parent.create(recursive: true);
      await _file.writeAsString(
        jsonEncode({'user': userId, 'saved_at': draft.savedAt.toUtc().toIso8601String(), 'draft': draft.data}),
      );
    } catch (_) {
      // A draft that cannot be saved stays in memory.
    }
  }

  @override
  Future<void> clear() async {
    try {
      if (await _file.exists()) await _file.delete();
    } catch (_) {}
  }
}
