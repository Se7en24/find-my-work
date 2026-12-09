import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/work_providers.dart';
import '../../core/icons.dart';
import '../../core/mode.dart';
import '../../core/secure_window.dart';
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
    final alerts = FmwNavItem(icon: FmwIcons.alerts, label: l.navAlerts);
    final items = mode == AppMode.seeker
        ? [
            FmwNavItem(icon: FmwIcons.jobs, label: l.navJobs),
            FmwNavItem(icon: FmwIcons.myJobs, label: l.navMyJobs, dot: owedToMe, badgeSemantics: l.myJobsOwedSpoken),
            alerts,
            FmwNavItem(icon: FmwIcons.me, label: l.navMe),
          ]
        : [
            FmwNavItem(icon: FmwIcons.myJobs, label: l.navMyPosts),
            FmwNavItem(icon: FmwIcons.plus, label: l.navPost),
            alerts,
            FmwNavItem(icon: FmwIcons.me, label: l.navMe),
          ];

    // The Me tab shows the phone number; the other tabs are not sensitive.
    return SecureScreen(
      active: navigationShell.currentIndex == _meIndex,
      child: Scaffold(
        body: VisibleRefresh(
          onRefresh: () => ref.read(compensationProvider.notifier).refresh(),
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
