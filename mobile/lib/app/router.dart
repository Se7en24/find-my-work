import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/mode.dart';
import '../features/employer/employer_alerts_screen.dart';
import '../features/employer/my_posts_screen.dart';
import '../features/employer/post_screen.dart';
import '../features/gallery/component_gallery_screen.dart';
import '../features/me/me_screen.dart';
import '../features/seeker/alerts_screen.dart';
import '../features/seeker/jobs_screen.dart';
import '../features/seeker/my_jobs_screen.dart';
import '../features/shell/app_shell.dart';
import 'providers.dart';

abstract final class Routes {
  // Seeker
  static const jobs = '/jobs';
  static const myJobs = '/my-jobs';
  static const alerts = '/alerts';
  static const me = '/me';
  // Employer
  static const posts = '/posts';
  static const post = '/post';
  static const employerAlerts = '/employer/alerts';
  static const employerMe = '/employer/me';
  // Shared, debug only
  static const gallery = '/gallery';

  static const seekerHome = jobs;
  static const employerHome = posts;

  static const _employerPaths = {posts, post, employerAlerts, employerMe};
  static const _seekerPaths = {jobs, myJobs, alerts, me};

  static String homeFor(AppMode m) => m == AppMode.seeker ? seekerHome : employerHome;

  /// Returns the home route when [path] belongs to the other mode, else null.
  static String? redirectFor(AppMode mode, String path) {
    if (mode == AppMode.seeker && _employerPaths.contains(path)) return seekerHome;
    if (mode == AppMode.employer && _seekerPaths.contains(path)) return employerHome;
    return null;
  }
}

/// Router with two tab shells (seeker, employer). Switching mode only changes
/// [modeProvider]; the redirect then lands the user on the other mode's home.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen<AppMode>(modeProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: Routes.seekerHome,
    refreshListenable: refresh,
    redirect: (context, state) => Routes.redirectFor(ref.read(modeProvider), state.uri.path),
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell, mode: AppMode.seeker),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.jobs, builder: (_, _) => const JobsScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.myJobs, builder: (_, _) => const MyJobsScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.alerts, builder: (_, _) => const AlertsScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.me, builder: (_, _) => const MeScreen())],
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(navigationShell: shell, mode: AppMode.employer),
        branches: [
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.posts, builder: (_, _) => const MyPostsScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.post, builder: (_, _) => const PostScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.employerAlerts, builder: (_, _) => const EmployerAlertsScreen())],
          ),
          StatefulShellBranch(
            routes: [GoRoute(path: Routes.employerMe, builder: (_, _) => const MeScreen())],
          ),
        ],
      ),
      if (kDebugMode) GoRoute(path: Routes.gallery, builder: (_, _) => const ComponentGalleryScreen()),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
