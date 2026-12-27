import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/mode.dart';
import '../core/secure_window.dart';
import '../data/feed/feed_models.dart';
import '../data/identity/models.dart';
import '../features/alerts/alert_settings_screen.dart';
import '../features/alerts/alert_target.dart' show AlertSheet;
import '../features/account/account_closed_screens.dart';
import '../features/account/delete_account_screen.dart';
import '../features/auth/blocked_screen.dart';
import '../features/auth/code_screen.dart';
import '../features/auth/load_error_screen.dart';
import '../features/auth/phone_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/auth/under18_screen.dart';
import '../features/auth/welcome_screen.dart';
import '../features/employer/applicants_screen.dart';
import '../features/employer/approval/approval_sent_screen.dart';
import '../features/employer/approval/hiring_details_screen.dart';
import '../features/employer/attendance_screen.dart';
import '../features/employer/owed_blocked.dart';
import '../features/employer/owed_screen.dart';
import '../features/employer/employer_alerts_screen.dart';
import '../features/employer/my_posts_screen.dart';
import '../features/employer/post/post_result_screens.dart';
import '../features/employer/post_detail_screen.dart';
import '../features/employer/post_preview_screen.dart';
import '../features/gallery/component_gallery_screen.dart';
import '../features/map/pin_picker_screen.dart';
import '../features/me/me_screen.dart';
import '../features/me/setup_screen.dart';
import '../features/onboarding/area_picker_screen.dart';
import '../features/onboarding/consent_screen.dart';
import '../features/onboarding/dob_screen.dart';
import '../features/onboarding/legal_text_screen.dart';
import '../features/onboarding/onboarding_profile_screen.dart';
import '../features/onboarding/role_screen.dart';
import '../features/ratings/ratings_screen.dart';
import '../features/safety/blocked_screen.dart';
import '../features/safety/safety_screen.dart';
import '../features/reliability/reliability_screen.dart';
import '../features/seeker/alerts_screen.dart';
import '../features/seeker/booking_screen.dart';
import '../features/seeker/job_detail_screen.dart';
import '../features/seeker/jobs_screen.dart';
import '../features/seeker/my_jobs_screen.dart';
import '../features/shell/app_shell.dart';
import 'providers.dart';
import 'session.dart';

abstract final class Routes {
  // Seeker
  static const jobs = '/jobs';
  static const jobDetail = '/jobs/:id';
  static const areaChange = '/area/change';
  static const booking = '/booking/:id';
  static const applicants = '/posts/:id/applicants';
  static const attendance = '/posts/:id/attendance';
  static const myJobs = '/my-jobs';
  static const alerts = '/alerts';
  static const me = '/me';
  static const alertSettings = '/settings/alerts';
  static const myRatings = '/my-ratings';
  static const blockedPeople = '/settings/blocked';
  static const myReliability = '/my-reliability';
  // Employer
  static const posts = '/posts';
  static const post = '/post';
  static const postPreview = '/post/preview';
  static const postPosted = '/post/posted';
  static const postHeld = '/post/held';
  static const postBlocked = '/post/blocked';
  static const postDetail = '/posts/:id';
  static const employerAlerts = '/employer/alerts';
  static const employerMe = '/employer/me';
  static const owed = '/employer/owed';
  static const approvalSent = '/employer/approval';
  static const hiringDetails = '/employer/details';
  // Sign in and sign up
  static const splash = '/splash';
  static const welcome = '/welcome';
  static const phone = '/phone';
  static const code = '/code';
  static const consent = '/consent';
  static const dob = '/onboarding/dob';
  static const role = '/onboarding/role';
  static const profile = '/onboarding/profile';
  static const under18 = '/under-18';
  static const blocked = '/blocked';
  static const accountClosing = '/account-closing';
  static const accountClosed = '/account-closed';
  static const deleteAccount = '/settings/delete';
  static const safety = '/settings/safety';
  static const loadError = '/load-error';
  static const area = '/area';
  static const pin = '/pin';
  static const legalTerms = '/legal/terms';
  static const legalPrivacy = '/legal/privacy';
  static const setupSeeker = '/setup/seeker';
  static const setupEmployer = '/setup/employer';
  // Shared, debug only
  static const gallery = '/gallery';

  static const seekerHome = jobs;
  static const employerHome = posts;

  static const _employerPaths = {
    posts,
    post,
    employerAlerts,
    employerMe,
    postPreview,
    postPosted,
    postHeld,
    postBlocked,
    owed,
    approvalSent,
    hiringDetails,
  };

  /// One of my applications (K09).
  static String bookingPath(String applicationId) => '/booking/$applicationId';

  /// The applicants of one own post (E08).
  static String applicantsPath(String jobId) => '/posts/$jobId/applicants';

  /// Who came? for one own post (E12).
  static String attendancePath(String jobId) => '/posts/$jobId/attendance';

  /// The detail of one job in the feed (K05).
  static String jobDetailPath(String id) => '/jobs/$id';

  /// The path of one own post (E07).
  static String postDetailPath(String id) => '/posts/$id';

  static bool _isEmployerPath(String path) => _employerPaths.contains(path) || path.startsWith('/posts/');
  static const _seekerPaths = {jobs, myJobs, alerts, me, areaChange};
  static bool _isSeekerPath(String path) =>
      _seekerPaths.contains(path) || path.startsWith('/jobs/') || path.startsWith('/booking/');
  static const _signedOutPaths = {welcome, phone, code};
  static const _onboardingPaths = {dob, role, profile, area, pin, legalTerms, legalPrivacy};
  static const _preHomePaths = {splash, welcome, phone, code, consent, dob, role, profile, under18, blocked, loadError, accountClosing, accountClosed};

  static String homeFor(AppMode m) => m == AppMode.seeker ? seekerHome : employerHome;

  static String setupFor(AppMode m) => m == AppMode.seeker ? setupSeeker : setupEmployer;

  /// Where the session says the user belongs, or null to stay on [path].
  /// Pure, so the whole routing table is tested without a widget tree.
  static String? sessionRedirect(SessionState s, OnboardingDraft draft, String path) {
    switch (s.phase) {
      case SessionPhase.restoring:
        return path == splash ? null : splash;
      case SessionPhase.signedOut:
        if (s.closedUntil != null) return path == accountClosed ? null : accountClosed;
        return _signedOutPaths.contains(path) ? null : welcome;
      case SessionPhase.loadFailed:
        return path == loadError ? null : loadError;
      case SessionPhase.signedIn:
        final me = s.me;
        if (me == null) return path == splash ? null : splash;
        if (s.under18) return path == under18 ? null : under18;
        switch (me.nextStep) {
          case NextStep.blocked:
            if (me.isClosing) return path == accountClosing ? null : accountClosing;
            return path == blocked ? null : blocked;
          case NextStep.ageBlocked:
            return path == under18 ? null : under18;
          case NextStep.acceptTerms:
            return path == consent || path.startsWith('/legal/') ? null : consent;
          case NextStep.completeOnboarding:
            if ((path == role || path == profile) && draft.dateOfBirth == null) return dob;
            if (path == profile && draft.mode == null) return role;
            return _onboardingPaths.contains(path) ? null : dob;
          case NextStep.home:
            if (_preHomePaths.contains(path)) return homeFor(me.activeMode ?? AppMode.seeker);
            return null;
        }
    }
  }

  /// Returns the home route when [path] belongs to the other mode, else null.
  static String? redirectFor(AppMode mode, String path) {
    if (mode == AppMode.seeker && _isEmployerPath(path)) return seekerHome;
    if (mode == AppMode.employer && _isSeekerPath(path)) return employerHome;
    return null;
  }
}

/// Router with two tab shells (seeker, employer) and the sign-in and sign-up
/// screens. Everything is decided by [Routes.sessionRedirect] (what the
/// server says in get_me) and then by the active mode.
final routerProvider = Provider<GoRouter>((ref) {
  final refresh = ValueNotifier<int>(0);
  ref.listen<AppMode>(modeProvider, (_, _) => refresh.value++);
  ref.listen<SessionState>(sessionProvider, (_, _) => refresh.value++);
  ref.listen<OnboardingDraft>(onboardingDraftProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  final router = GoRouter(
    initialLocation: Routes.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final path = state.uri.path;
      final session = ref.read(sessionProvider);
      final bySession = Routes.sessionRedirect(session, ref.read(onboardingDraftProvider), path);
      if (bySession != null) return bySession;
      if (session.phase != SessionPhase.signedIn) return null;
      return Routes.redirectFor(ref.read(modeProvider), path);
    },
    routes: [
      GoRoute(path: Routes.splash, builder: (_, _) => const SplashScreen()),
      GoRoute(path: Routes.welcome, builder: (_, _) => const WelcomeScreen()),
      GoRoute(
        path: Routes.phone,
        builder: (_, _) => const SecureScreen(child: PhoneScreen()),
      ),
      GoRoute(
        path: Routes.code,
        builder: (_, _) => const SecureScreen(child: CodeScreen()),
      ),
      GoRoute(path: Routes.consent, builder: (_, _) => const ConsentScreen()),
      GoRoute(
        path: Routes.dob,
        builder: (_, _) => const SecureScreen(child: DobScreen()),
      ),
      GoRoute(path: Routes.role, builder: (_, _) => const RoleScreen()),
      GoRoute(
        path: Routes.profile,
        builder: (_, _) => const SecureScreen(child: OnboardingProfileScreen()),
      ),
      GoRoute(path: Routes.under18, builder: (_, _) => const Under18Screen()),
      GoRoute(path: Routes.blocked, builder: (_, _) => const BlockedScreen()),
      GoRoute(path: Routes.accountClosing, builder: (_, _) => const AccountClosingScreen()),
      GoRoute(path: Routes.accountClosed, builder: (_, _) => const AccountClosedScreen()),
      GoRoute(
        path: Routes.deleteAccount,
        builder: (_, _) => const SecureScreen(child: DeleteAccountScreen()),
      ),
      GoRoute(path: Routes.safety, builder: (_, _) => const SafetyScreen()),
      GoRoute(path: Routes.loadError, builder: (_, _) => const LoadErrorScreen()),
      GoRoute(
        path: Routes.area,
        builder: (_, _) => const SecureScreen(child: AreaPickerScreen()),
      ),
      GoRoute(
        path: Routes.areaChange,
        builder: (_, _) => const SecureScreen(child: AreaPickerScreen(changeMode: true)),
      ),
      GoRoute(
        path: Routes.jobDetail,
        builder: (_, state) => JobDetailScreen(
          jobId: state.pathParameters['id']!,
          card: state.extra is FeedJob ? state.extra! as FeedJob : null,
        ),
      ),
      GoRoute(
        path: Routes.booking,
        builder: (_, state) => BookingScreen(
          applicationId: state.pathParameters['id']!,
          openSheet: state.extra is AlertSheet ? state.extra! as AlertSheet : null,
        ),
      ),
      GoRoute(
        path: Routes.applicants,
        builder: (_, state) => SecureScreen(child: ApplicantsScreen(jobId: state.pathParameters['id']!)),
      ),
      GoRoute(path: Routes.myRatings, builder: (_, _) => const RatingsScreen()),
      GoRoute(path: Routes.blockedPeople, builder: (_, _) => const BlockedPeopleScreen()),
      GoRoute(path: Routes.myReliability, builder: (_, _) => const ReliabilityScreen()),
      GoRoute(
        path: Routes.alertSettings,
        builder: (_, _) => const AlertSettingsScreen(),
      ),
      GoRoute(
        path: Routes.pin,
        builder: (_, state) => SecureScreen(child: PinPickerScreen(initial: state.extra as GeoPoint?)),
      ),
      GoRoute(
        path: Routes.legalTerms,
        builder: (_, _) => const LegalTextScreen(doc: LegalDoc.terms),
      ),
      GoRoute(
        path: Routes.legalPrivacy,
        builder: (_, _) => const LegalTextScreen(doc: LegalDoc.privacy),
      ),
      GoRoute(
        path: Routes.setupSeeker,
        builder: (_, _) => const SecureScreen(child: SetupScreen(mode: AppMode.seeker)),
      ),
      GoRoute(
        path: Routes.setupEmployer,
        builder: (_, _) => const SecureScreen(child: SetupScreen(mode: AppMode.employer)),
      ),
      GoRoute(path: Routes.postPreview, builder: (_, _) => const PostPreviewScreen()),
      GoRoute(
        path: Routes.postPosted,
        builder: (_, state) => PostedScreen(args: state.extra! as PostedArgs),
      ),
      GoRoute(
        path: Routes.postHeld,
        builder: (_, state) => PostHeldScreen(args: state.extra! as PostedArgs),
      ),
      GoRoute(
        path: Routes.postBlocked,
        builder: (_, state) => PostBlockedScreen(hintTotal: state.extra is int ? state.extra! as int : null),
      ),
      GoRoute(
        path: Routes.approvalSent,
        builder: (_, _) => const SecureScreen(child: ApprovalSentScreen()),
      ),
      GoRoute(
        path: Routes.hiringDetails,
        builder: (_, _) => const SecureScreen(child: HiringDetailsScreen()),
      ),
      GoRoute(
        path: Routes.owed,
        builder: (_, state) =>
            SecureScreen(child: OwedScreen(topLine: state.extra is String ? state.extra! as String : null)),
      ),
      GoRoute(
        path: Routes.attendance,
        builder: (_, state) => AttendanceScreen(jobId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.postDetail,
        builder: (_, state) => PostDetailScreen(jobId: state.pathParameters['id']!),
      ),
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
            routes: [GoRoute(path: Routes.post, builder: (_, _) => const PostGate())],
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
