import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/crash_reporter.dart';
import '../core/mode.dart';
import '../core/safe_report.dart';
import '../data/employer/draft_store.dart';
import '../data/feed/feed_cache.dart';
import '../data/identity/api_error.dart';
import '../data/identity/models.dart';
import '../data/identity/repositories.dart';
import '../data/work/local_stores.dart';
import 'account_providers.dart';
import 'alerts_providers.dart';

// ---------------------------------------------------------------------------
// Backend and infrastructure providers. main() and tests override these.
// ---------------------------------------------------------------------------

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => throw UnimplementedError('authRepositoryProvider must be overridden'),
);

final identityApiProvider = Provider<IdentityApi>(
  (ref) => throw UnimplementedError('identityApiProvider must be overridden'),
);

/// Every caught error goes here. Never put phone numbers or names in a report
/// (D20): use [reportCaught].
final crashReporterProvider = Provider<CrashReporter>((ref) => LogCrashReporter());

/// Wall clock as a function, so countdown tests can move time.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Where the last feed page is kept. The default keeps nothing; main() gives the
/// real file cache and tests give a fake one. Cleared at log out.
final feedCacheProvider = Provider<FeedCache>((ref) => const NoFeedCache());

/// The saved My Jobs list, cleared at log out like the feed.
final myJobsCacheProvider = Provider<MyJobsCache>((ref) => const NoMyJobsCache());

/// "Already seen" marks per user (first-time lines).
final seenFlagsProvider = Provider<SeenFlags>((ref) => MemorySeenFlags());

/// The one post draft kept between app starts. main() gives it a file.
final postDraftStoreProvider = Provider<PostDraftStore>((ref) => const NoPostDraftStore());

final publicConfigProvider = FutureProvider<PublicConfig>((ref) => ref.watch(identityApiProvider).getPublicConfig());
final areasProvider = FutureProvider<List<Area>>((ref) => ref.watch(identityApiProvider).getAreas());
final categorySlugsProvider = FutureProvider<List<String>>((ref) => ref.watch(identityApiProvider).getCategorySlugs());

// ---------------------------------------------------------------------------
// Session
// ---------------------------------------------------------------------------

enum SessionPhase {
  /// A saved login is being checked with the server.
  restoring,
  signedOut,
  signedIn,

  /// A saved login exists but the server could not be reached.
  loadFailed,
}

@immutable
class SessionState {
  const SessionState({required this.phase, this.me, this.loginEnded = false, this.error, this.under18 = false, this.closedUntil});

  final SessionPhase phase;
  final Me? me;

  /// True when a saved login stopped working: the welcome screen shows a banner.
  final bool loginEnded;
  final ApiError? error;

  /// Set when the server refused the date of birth during this session.
  final bool under18;

  /// Set for a moment after the person deleted the account: signed out, and the closing screen shows this date.
  final DateTime? closedUntil;

  static const SessionState signedOut = SessionState(phase: SessionPhase.signedOut);
}

/// Owns "who is signed in and what does the server say they should see".
class SessionController extends Notifier<SessionState> {
  StreamSubscription<void>? _endedSub;

  AuthRepository get _auth => ref.read(authRepositoryProvider);
  IdentityApi get _api => ref.read(identityApiProvider);

  @override
  SessionState build() {
    final auth = ref.read(authRepositoryProvider);
    _endedSub = auth.sessionEnded.listen((_) {
      if (state.phase != SessionPhase.signedOut) _endLogin(loginEnded: true);
    });
    ref.onDispose(() => _endedSub?.cancel());
    if (auth.hasSession) {
      Future.microtask(refresh);
      return const SessionState(phase: SessionPhase.restoring);
    }
    return SessionState.signedOut;
  }

  /// Asks the server where this user stands (get_me) and updates the state.
  Future<void> refresh() async {
    try {
      final me = await _api.getMe();
      state = SessionState(phase: SessionPhase.signedIn, me: me, under18: state.under18);
    } on ApiError catch (e, s) {
      if (e.code == ApiErrorCode.unauthorized) {
        _endLogin(loginEnded: true);
      } else if (state.me != null) {
        // Keep what we know; the caller shows the failure on its own screen.
        state = SessionState(phase: SessionPhase.signedIn, me: state.me, under18: state.under18);
        rethrow;
      } else {
        reportCaught(ref.read(crashReporterProvider), e, s, source: 'session');
        state = SessionState(phase: SessionPhase.loadFailed, error: e);
      }
    }
  }

  /// Called after a code was accepted: the session exists, now load the user.
  Future<void> afterCodeAccepted() async {
    state = const SessionState(phase: SessionPhase.restoring);
    await refresh();
  }

  /// The server refused the date of birth: show the under 18 screen.
  void markUnder18() => state = SessionState(phase: SessionPhase.signedIn, me: state.me, under18: true);

  /// Log out always works, even offline: the phone signs out at once.
  Future<void> logout() async {
    // This phone stops getting this person's alerts while the login still works (a second at most, never blocks offline).
    await unregisterThisDevice(ref, state.me?.userId ?? '');
    final done = _auth.signOut();
    _endLogin(loginEnded: false);
    unawaited(done);
  }

  /// The server closed the account (request_account_deletion) and ended every login. The phone forgets everything at
  /// once and the closing screen shows [purgeAt]; [acknowledgeClosed] then leaves it.
  void deletionRequested(DateTime purgeAt) {
    final done = _auth.signOut();
    _endLogin(loginEnded: false, closedUntil: purgeAt);
    unawaited(done);
  }

  void acknowledgeClosed() {
    if (state.closedUntil != null) state = SessionState.signedOut;
  }

  /// "Keep my account" in the grace period: the server reopens it, then the state is read again.
  Future<void> keepAccount() async {
    await ref.read(accountApiProvider).cancelDeletion();
    await refresh();
  }

  void _endLogin({required bool loginEnded, DateTime? closedUntil}) {
    state = SessionState(phase: SessionPhase.signedOut, loginEnded: loginEnded, closedUntil: closedUntil);
    ref.read(onboardingDraftProvider.notifier).clear();
    ref.invalidate(loginFlowProvider);
    unawaited(ref.read(feedCacheProvider).clear());
    unawaited(ref.read(myJobsCacheProvider).clear());
    unawaited(ref.read(alertsCacheProvider).clear());
    unawaited(ref.read(postDraftStoreProvider).clear());
    unawaited(ref.read(seenFlagsProvider).clear());          // L-7: the seen marks and alert settings go too (ids and words only, but they belong to this person)
    unawaited(ref.read(alertPrefsProvider).clear());
  }

  /// Instant switch to a space that already exists (S1-31). The UI changes at
  /// once; the server is told the last space in the background and a failure
  /// is retried quietly. Returns false when the space needs the one-time setup.
  bool switchSpace(AppMode target) {
    final me = state.me;
    if (me == null || !me.hasSpace(target)) return false;
    state = SessionState(
      phase: SessionPhase.signedIn,
      me: me.copyWith(activeMode: target),
      under18: state.under18,
    );
    unawaited(_persistMode(target));
    return true;
  }

  Future<void> _persistMode(AppMode target, {int attempt = 0}) async {
    try {
      await _api.setActiveMode(target);
    } on ApiError catch (e, s) {
      final retryable = e.code == ApiErrorCode.network || e.code == ApiErrorCode.server;
      if (retryable && attempt < 2) {
        await Future<void>.delayed(Duration(seconds: 3 * (attempt + 1)));
        if (state.me?.activeMode == target) return _persistMode(target, attempt: attempt + 1);
        return;
      }
      if (e.code == ApiErrorCode.unauthorized) {
        _endLogin(loginEnded: true);
        return;
      }
      reportCaught(ref.read(crashReporterProvider), e, s, source: 'switch');
    }
  }

  /// The worker's area was saved on the server: show it at once, then confirm
  /// with the server in the background (a failure keeps the local value).
  void applySeekerArea(int areaId) {
    final me = state.me;
    if (me == null) return;
    state = SessionState(
      phase: SessionPhase.signedIn,
      me: me.copyWith(seekerAreaId: areaId),
      under18: state.under18,
    );
    unawaited(refresh().catchError((Object _) {}));
  }

  /// After the one-time setup was saved the user is in the new space. The
  /// local state is updated at once and then confirmed with the server.
  Future<void> spaceSetUp(AppMode mode) async {
    final me = state.me;
    if (me != null) {
      state = SessionState(
        phase: SessionPhase.signedIn,
        me: me.copyWith(
          activeMode: mode,
          hasSeeker: mode == AppMode.seeker ? true : me.hasSeeker,
          hasEmployer: mode == AppMode.employer ? true : me.hasEmployer,
        ),
        under18: state.under18,
      );
    }
    try {
      await refresh();
    } on ApiError {
      // The optimistic state stands; the next start reads the real one.
    }
  }
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(SessionController.new);

// ---------------------------------------------------------------------------
// Phone login flow (S03 and S04)
// ---------------------------------------------------------------------------

/// Number of wrong codes before the lockout (UX 2.1.3: the 5th wrong code locks).
const int maxWrongCodes = 5;
const Duration resendWait = Duration(seconds: 60);
const Duration codeLifetime = Duration(seconds: 300);
const Duration lockoutLength = Duration(minutes: 15);

@immutable
class LoginState {
  const LoginState({this.phone10, this.sentAt, this.resendAt, this.wrongTries = 0, this.lockedUntil});

  /// The 10 digits after +91.
  final String? phone10;
  final DateTime? sentAt;
  final DateTime? resendAt;
  final int wrongTries;
  final DateTime? lockedUntil;

  LoginState copyWith({
    String? phone10,
    DateTime? sentAt,
    DateTime? resendAt,
    int? wrongTries,
    DateTime? lockedUntil,
    bool clearLock = false,
  }) => LoginState(
    phone10: phone10 ?? this.phone10,
    sentAt: sentAt ?? this.sentAt,
    resendAt: resendAt ?? this.resendAt,
    wrongTries: wrongTries ?? this.wrongTries,
    lockedUntil: clearLock ? null : (lockedUntil ?? this.lockedUntil),
  );
}

enum VerifyOutcome { success, wrong, expired, locked }

class LoginFlow extends Notifier<LoginState> {
  @override
  LoginState build() => const LoginState();

  DateTime _now() => ref.read(clockProvider)();

  /// Sends a code. Throws [ApiError]. A new code kills the old one, so the
  /// wrong-code count restarts.
  Future<void> requestCode(String phone10) async {
    await ref.read(authRepositoryProvider).requestCode('+91$phone10');
    final now = _now();
    state = LoginState(phone10: phone10, sentAt: now, resendAt: now.add(resendWait));
  }

  /// Keeps the number but forgets the code (the "Wrong number?" path).
  void changeNumber() => state = LoginState(phone10: state.phone10);

  /// Records that the server refused a send because one was sent a moment ago.
  void setResendAt(DateTime at) => state = state.copyWith(resendAt: at);

  /// Checks a typed code. Throws [ApiError] for network and server failures.
  Future<VerifyOutcome> verify(String code) async {
    final phone = state.phone10;
    if (phone == null) return VerifyOutcome.expired;
    final now = _now();
    if (state.lockedUntil != null && state.lockedUntil!.isAfter(now)) return VerifyOutcome.locked;
    try {
      await ref.read(authRepositoryProvider).verifyCode('+91$phone', code);
      return VerifyOutcome.success;
    } on ApiError catch (e) {
      if (e.code != ApiErrorCode.otpInvalid) rethrow;
      final sent = state.sentAt;
      if (sent != null && _now().difference(sent) >= codeLifetime) return VerifyOutcome.expired;
      final wrong = state.wrongTries + 1;
      if (wrong >= maxWrongCodes) {
        state = state.copyWith(wrongTries: wrong, lockedUntil: _now().add(lockoutLength));
        return VerifyOutcome.locked;
      }
      state = state.copyWith(wrongTries: wrong);
      return VerifyOutcome.wrong;
    }
  }
}

final loginFlowProvider = NotifierProvider<LoginFlow, LoginState>(LoginFlow.new);

// ---------------------------------------------------------------------------
// Onboarding draft (the server creates the home space in one call at the end)
// ---------------------------------------------------------------------------

@immutable
class OnboardingDraft {
  const OnboardingDraft({this.dateOfBirth, this.mode});
  final DateTime? dateOfBirth;
  final AppMode? mode;
}

class OnboardingDraftNotifier extends Notifier<OnboardingDraft> {
  @override
  OnboardingDraft build() => const OnboardingDraft();

  void setDob(DateTime dob) => state = OnboardingDraft(dateOfBirth: dob, mode: state.mode);
  void setMode(AppMode mode) => state = OnboardingDraft(dateOfBirth: state.dateOfBirth, mode: mode);
  void clear() => state = const OnboardingDraft();
}

final onboardingDraftProvider = NotifierProvider<OnboardingDraftNotifier, OnboardingDraft>(OnboardingDraftNotifier.new);
