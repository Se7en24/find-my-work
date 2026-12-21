import 'package:flutter_riverpod/flutter_riverpod.dart';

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
