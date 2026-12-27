import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/identity/models.dart' show SafetyHelp;
import '../data/safety/safety_api.dart';
import 'session.dart';
import 'work_providers.dart' show workApiProvider;

/// Report, block and the blocked list. main() and tests override it.
final safetyApiProvider = Provider<SafetyApi>((ref) => throw UnimplementedError('safetyApiProvider must be overridden'));

/// `features.reports` and `features.blocks` of the public config. Until the config is known (or when the
/// server says no) the menus stay away.
final reportsOnProvider = Provider<bool>((ref) => ref.watch(publicConfigProvider).value?.reportsOn ?? false);
final blocksOnProvider = Provider<bool>((ref) => ref.watch(publicConfigProvider).value?.blocksOn ?? false);

/// The blocked list. Reloaded on every open of the screen; never shown stale as current.
final blockedProvider = FutureProvider<List<BlockedPerson>>((ref) {
  ref.watch(sessionProvider.select((s) => s.me?.userId));
  return ref.watch(safetyApiProvider).blocks();
}, retry: (_, _) => null);

/// Whether the help line block may be shown. The numbers come from `safety_help` of the public config and the
/// founder flips `verified` once every number is checked (D33 #7). Until then a release build shows nothing
/// (a wrong emergency number is worse than none); test builds show the block with a "not checked" line.
bool safetyHelpVisible(SafetyHelp help, {bool release = kReleaseMode}) =>
    help.lines.any((l) => const {'emergency', 'women', 'child', 'cyber'}.contains(l.code)) && (help.verified || !release);

final safetyHelpProvider = Provider<SafetyHelp>((ref) => ref.watch(publicConfigProvider).value?.safetyHelp ?? const SafetyHelp());

final safetyHelpVisibleProvider = Provider<bool>((ref) => safetyHelpVisible(ref.watch(safetyHelpProvider)));

/// What blocking an employer does to the worker's own Confirmed booking before it starts (D34 #2): the same
/// early or late reliability event as cancelling it. [free] is a cancel inside the free window, [none] when the
/// server says nothing is recorded.
enum WorkerBlockEffect { free, early, late, none }

typedef WorkerBlockEffectLoader = Future<WorkerBlockEffect> Function(String applicationId);

/// SEAM for the backend builder (D34 #2). Today the effect is read from the existing `get_cancel_preview` of the
/// booking, because a block now counts exactly like that cancel. If the backend adds its own block preview (or
/// `block_user` starts to answer the effect), replace this one function: the block sheet only asks it for an
/// effect and shows the same words as the cancel sheet. Tests override it.
final workerBlockEffectProvider = Provider<WorkerBlockEffectLoader>((ref) => (applicationId) async {
  final p = await ref.read(workApiProvider).cancelPreview(applicationId);
  return switch (p.kind) {
    'early' => WorkerBlockEffect.early,
    'late' => WorkerBlockEffect.late,
    'free' => WorkerBlockEffect.free,
    _ => WorkerBlockEffect.none,
  };
});
