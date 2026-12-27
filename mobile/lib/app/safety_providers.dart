import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/identity/models.dart' show SafetyHelp;
import '../data/safety/safety_api.dart';
import 'session.dart';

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
