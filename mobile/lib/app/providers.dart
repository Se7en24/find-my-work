import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/mode.dart';
import '../data/mock_data.dart';
import '../data/models.dart';
import 'session.dart';

/// Which side of the product the user is on. Drives the theme accent, the
/// bottom bar and the route set (the router redirects on change). It follows
/// the active space the server reports (see [sessionProvider]); the switch in
/// the Me tab goes through [SessionController.switchSpace].
class ModeNotifier extends Notifier<AppMode> {
  @override
  AppMode build() => ref.watch(sessionProvider.select((s) => s.me?.activeMode)) ?? AppMode.seeker;

  void set(AppMode mode) => state = mode;
}

final modeProvider = NotifierProvider<ModeNotifier, AppMode>(ModeNotifier.new);

/// "Now" is a provider so tests and previews can pin the clock.
final nowProvider = Provider<DateTime>((ref) => DateTime.now());

final seekerAlertsProvider = Provider<List<AlertItem>>((ref) => MockData.alerts(ref.watch(nowProvider)));

final unreadAlertsProvider = Provider<int>((ref) {
  final mode = ref.watch(modeProvider);
  if (mode == AppMode.employer) return 0;
  return ref.watch(seekerAlertsProvider).where((a) => a.unread).length;
});
