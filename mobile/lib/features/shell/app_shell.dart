import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/alerts_providers.dart';
import '../../app/session.dart';
import '../../app/work_providers.dart';
import '../../core/icons.dart';
import '../../core/mode.dart';
import '../../core/secure_window.dart';
import '../../data/identity/models.dart' show AppModeWire;
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_bottom_bar.dart';
import '../../widgets/visible_refresh.dart';

/// Tab shell. Seeker: Jobs, My Jobs, Alerts, Me. Employer: My Posts, Post
/// (raised centre), Alerts, Me. The bar is the custom [FmwBottomBar].
///
/// It also keeps the money lists fresh while the app is in front (there is no
/// push in slice 5a): the My Jobs tab shows a dot while something is owed to
/// the worker (UX 2.20.0, S5a-Q31).
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell, required this.mode});

  final StatefulNavigationShell navigationShell;
  final AppMode mode;

  /// Me is the last tab in both modes.
  static const int _meIndex = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final owedToMe = ref.watch(compensationProvider.select((s) => s.workerOpen.isNotEmpty));
    final unread = ref.watch(unreadProvider);
    final here = unread.of(spaceOf(mode));
    final otherCount = unread.of(spaceOf(mode.other));
    final hasOther = ref.watch(sessionProvider.select((s) => s.me?.hasSpace(mode.other) ?? false));
    final alerts = FmwNavItem(
      icon: FmwIcons.alerts,
      label: l.navAlerts,
      badgeCount: here,
      badgeSemantics: l.alertsBadgeSemantics(here),
    );
    // A dot on Me while the other space has unread alerts (UX 1.6).
    final meItem = FmwNavItem(
      icon: FmwIcons.me,
      label: l.navMe,
      dot: hasOther && otherCount > 0,
      badgeSemantics: mode == AppMode.seeker ? l.alertsOtherHiring(otherCount) : l.alertsOtherFinding(otherCount),
    );
    final items = mode == AppMode.seeker
        ? [
            FmwNavItem(icon: FmwIcons.jobs, label: l.navJobs),
            FmwNavItem(icon: FmwIcons.myJobs, label: l.navMyJobs, dot: owedToMe, badgeSemantics: l.myJobsOwedSpoken),
            alerts,
            meItem,
          ]
        : [
            FmwNavItem(icon: FmwIcons.myJobs, label: l.navMyPosts),
            FmwNavItem(icon: FmwIcons.plus, label: l.navPost),
            alerts,
            meItem,
          ];

    // The Me tab shows the phone number; the other tabs are not sensitive.
    return SecureScreen(
      active: navigationShell.currentIndex == _meIndex,
      child: Scaffold(
        body: VisibleRefresh(
          onRefresh: () async {
            // The bell count and the phone's alert setting follow the same minute and the return to the app.
            unawaited(ref.read(unreadProvider.notifier).refresh());
            unawaited(ref.read(pushProvider.notifier).refreshPermission());
            // The worker's step (banner, greyed cards) follows the same minute; only the worker space has one.
            if (mode == AppMode.seeker) ref.invalidate(standingProvider);
            await ref.read(compensationProvider.notifier).refresh();
          },
          isOffline: () => ref.read(compensationProvider).offline,
          child: navigationShell,
        ),
        bottomNavigationBar: FmwBottomBar(
          items: items,
          currentIndex: navigationShell.currentIndex,
          raisedIndex: mode == AppMode.employer ? 1 : null,
          onTap: (i) => navigationShell.goBranch(i, initialLocation: i == navigationShell.currentIndex),
        ),
      ),
    );
  }
}
