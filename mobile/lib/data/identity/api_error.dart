/// Every failure the app can get from the backend, as a typed value.
///
/// Branch on [ApiErrorCode], never on server text (SLICE0_LOG, API table). The
/// mapping from a code to the words the user reads lives in
/// `features/auth/error_text.dart` and uses the ARB copy table.
enum ApiErrorCode {
  // Transport
  network,
  server,
  unauthorized,
  unknown,

  // Account and gates
  accountInactive,
  onboardingRequired,
  consentRequired,
  consentOutdated,
  rateLimited,

  // Consent and spaces
  versionMismatch,
  ageDeclarationRequired,
  invalidLocale,
  alreadyOnboarded,
  alreadySetUp,
  needsSetup,
  unknownField,

  // Field validation (complete_onboarding, setup_space, profile RPCs)
  invalidMode,
  invalidName,
  invalidBusinessType,
  invalidLocation,
  outsidePilotArea,
  invalidArea,
  invalidSkills,
  invalidLanguages,
  invalidRadius,
  invalidBio,
  invalidAddress,

  // Posting a job and cancelling it (slice 2)
  invalidText,
  invalidCategory,
  invalidPay,
  invalidSchedule,
  startOutOfRange,
  invalidSiteKind,
  invalidCounts,
  newEmployerLimit,
  invalidPlace,
  invalidPayload,
  tooManyActiveJobs,
  compensationOwed,
  employerProfileRequired,
  invalidReason,
  notFound,
  invalidState,
  remindTooSoon,
  ratingWindowClosed,
  notRateable,
  alreadyRated,
  invalidStars,
  invalidTag,
  tooManyDisputes,
  blockLimit,

  // Deleting the account and a suspended other side (slice 7 round 2)
  reauthRequired,
  partyUnavailable,

  // The worker feed and job detail (slice 3)
  jobNotFound,
  seekerProfileRequired,
  areaRequired,
  invalidLimit,
  invalidCursor,
  invalidDateRange,
  invalidFilter,

  // Applying, deciding and contact (slice 4)
  alreadyApplied,
  alreadyWithdrawn,
  applyLimit,
  jobFull,
  jobNotOpen,
  jobStarted,
  applicationsClosed,
  tooManyPending,
  ownJob,
  seekerUnavailable,
  jobUnderReview,
  removalUnavailable,
  noBackupAvailable,
  promptNotDelivered,
  notAccepted,
  contactExpired,
  workerNotConfirmed,
  applicationsPaused,
  restrictedShortNotice,
  restrictedOneBooking,
  invalidDecision,

  // Lifecycle, money and attendance (slice 5a)
  notEnded,
  attendanceIncomplete,
  correctionWindowClosed,

  // The employer approval gate (D30)
  hiringPaused,
  employerNotApproved,
  reviewNotAllowed,

  /// The call did not finish in time (set by the app, never by the server).
  timeout,

  // Phone login (GoTrue)
  otpInvalid,
  otpRateLimited,
  otpSmsFailed;

  /// Maps the `message` of a PostgREST error (the stable code) to a typed value.
  static ApiErrorCode fromServer(String? message) => switch (message) {
    'ACCOUNT_INACTIVE' => accountInactive,
    'ONBOARDING_REQUIRED' => onboardingRequired,
    'CONSENT_REQUIRED' => consentRequired,
    'CONSENT_OUTDATED' => consentOutdated,
    'RATE_LIMITED' => rateLimited,
    'VERSION_MISMATCH' => versionMismatch,
    'AGE_DECLARATION_REQUIRED' => ageDeclarationRequired,
    'INVALID_LOCALE' => invalidLocale,
    'ALREADY_ONBOARDED' => alreadyOnboarded,
    'ALREADY_SET_UP' => alreadySetUp,
    'NEEDS_SETUP' => needsSetup,
    'UNKNOWN_FIELD' => unknownField,
    'INVALID_MODE' => invalidMode,
    'INVALID_NAME' => invalidName,
    'INVALID_BUSINESS_TYPE' => invalidBusinessType,
    'INVALID_LOCATION' => invalidLocation,
    'OUTSIDE_PILOT_AREA' => outsidePilotArea,
    'INVALID_AREA' => invalidArea,
    'INVALID_SKILLS' => invalidSkills,
    'INVALID_LANGUAGES' => invalidLanguages,
    'INVALID_RADIUS' => invalidRadius,
    'INVALID_BIO' => invalidBio,
    'INVALID_ADDRESS' => invalidAddress,
    'INVALID_TEXT' => invalidText,
    'INVALID_CATEGORY' => invalidCategory,
    'INVALID_PAY' => invalidPay,
    'INVALID_SCHEDULE' => invalidSchedule,
    'START_OUT_OF_RANGE' => startOutOfRange,
    'INVALID_SITE_KIND' => invalidSiteKind,
    'INVALID_COUNTS' => invalidCounts,
    'NEW_EMPLOYER_LIMIT' => newEmployerLimit,
    'INVALID_PLACE' => invalidPlace,
    'INVALID_PAYLOAD' => invalidPayload,
    'TOO_MANY_ACTIVE_JOBS' => tooManyActiveJobs,
    'COMPENSATION_OWED' => compensationOwed,
    'EMPLOYER_PROFILE_REQUIRED' => employerProfileRequired,
    'INVALID_REASON' => invalidReason,
    'NOT_FOUND' => notFound,
    'INVALID_STATE' => invalidState,
    'REMIND_TOO_SOON' => remindTooSoon,
    'RATING_WINDOW_CLOSED' => ratingWindowClosed,
    'NOT_RATEABLE' => notRateable,
    'ALREADY_RATED' => alreadyRated,
    'INVALID_STARS' => invalidStars,
    'INVALID_TAG' => invalidTag,
    'TOO_MANY_DISPUTES' => tooManyDisputes,
    'BLOCK_LIMIT' => blockLimit,
    'REAUTH_REQUIRED' => reauthRequired,
    'PARTY_UNAVAILABLE' => partyUnavailable,
    'JOB_NOT_FOUND' => jobNotFound,
    'SEEKER_PROFILE_REQUIRED' => seekerProfileRequired,
    'AREA_REQUIRED' => areaRequired,
    'INVALID_LIMIT' => invalidLimit,
    'INVALID_CURSOR' => invalidCursor,
    'INVALID_DATE_RANGE' => invalidDateRange,
    'INVALID_FILTER' => invalidFilter,
    'ALREADY_APPLIED' => alreadyApplied,
    'ALREADY_WITHDRAWN' => alreadyWithdrawn,
    'APPLY_LIMIT' => applyLimit,
    'JOB_FULL' => jobFull,
    'JOB_NOT_OPEN' => jobNotOpen,
    'JOB_STARTED' => jobStarted,
    'APPLICATIONS_CLOSED' => applicationsClosed,
    'TOO_MANY_PENDING' => tooManyPending,
    'OWN_JOB' => ownJob,
    'SEEKER_UNAVAILABLE' => seekerUnavailable,
    'JOB_UNDER_REVIEW' => jobUnderReview,
    'REMOVAL_UNAVAILABLE' => removalUnavailable,
    'NO_BACKUP_AVAILABLE' => noBackupAvailable,
    'PROMPT_NOT_DELIVERED' => promptNotDelivered,
    'NOT_ACCEPTED' => notAccepted,
    'CONTACT_EXPIRED' => contactExpired,
    'WORKER_NOT_CONFIRMED' => workerNotConfirmed,
    'APPLICATIONS_PAUSED' => applicationsPaused,
    'RESTRICTED_SHORT_NOTICE' => restrictedShortNotice,
    'RESTRICTED_ONE_BOOKING' => restrictedOneBooking,
    'INVALID_DECISION' => invalidDecision,
    'NOT_ENDED' => notEnded,
    'ATTENDANCE_INCOMPLETE' => attendanceIncomplete,
    'CORRECTION_WINDOW_CLOSED' => correctionWindowClosed,
    'HIRING_PAUSED' => hiringPaused,
    'EMPLOYER_NOT_APPROVED' => employerNotApproved,
    'REVIEW_NOT_ALLOWED' => reviewNotAllowed,
    _ => unknown,
  };
}

/// A typed backend failure. Its [toString] is safe to send to a crash
/// reporter: it carries only the code and the server hint (for example
/// `seeker`), never a message body, phone number, name or location.
class ApiError implements Exception {
  const ApiError(this.code, {this.hint, this.retryAfter});

  final ApiErrorCode code;

  /// Server hint, for example the space to set up (`seeker` or `employer`).
  final String? hint;

  /// For rate limits: how long the server asked us to wait, when known.
  final Duration? retryAfter;

  @override
  String toString() => 'ApiError(${code.name}${hint == null ? '' : ':$hint'})';
}
