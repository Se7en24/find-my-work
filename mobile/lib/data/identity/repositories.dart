import '../../core/mode.dart';
import 'models.dart';

/// Phone login and the saved session. Implemented by Supabase auth in the app
/// and by a fake in widget tests (no network in tests).
///
/// All methods throw [ApiError] on failure.
abstract interface class AuthRepository {
  /// True when a saved login exists on this phone (it may still be revoked).
  bool get hasSession;

  /// The signed-in person's own number (`+919876543210`), when known. Shown
  /// only to them, on "We will call ..."; never kept or reported.
  String? get ownPhone;

  /// Fires when a saved login stops working (revoked or expired refresh token).
  Stream<void> get sessionEnded;

  /// Sends one SMS code to [phoneE164] (for example `+919876543210`).
  Future<void> requestCode(String phoneE164);

  /// Checks the code. On success the session is saved on this phone.
  Future<void> verifyCode(String phoneE164, String code);

  /// Ends the session on this phone at once, even offline. The server is told
  /// later and a failure to tell it is never shown to the user.
  Future<void> signOut();
}

/// The identity RPCs (SLICE0_LOG, "API table for the app developer").
/// Writes go through RPCs only; the two reference reads are plain selects.
abstract interface class IdentityApi {
  Future<Me> getMe();
  Future<PublicConfig> getPublicConfig();

  Future<void> acceptTerms({required String termsVersion, required String privacyVersion});

  /// Creates the home space. Returns [WriteResult.ageNotEligible] or
  /// [WriteResult.textRejected] for the two HTTP 200 refusals.
  Future<WriteResult> completeOnboarding(OnboardingInput input);

  /// Instant switch to a space that exists. Throws [ApiErrorCode.needsSetup]
  /// (hint = the space) when it does not.
  Future<void> setActiveMode(AppMode mode);

  /// One-time creation of the second space; the user is then in it.
  Future<WriteResult> setupSpace(SpaceSetupInput input);

  /// `get_my_hiring_details` (the owner's approved details and a waiting change).
  Future<HiringDetails> getMyHiringDetails();

  /// `upsert_employer_profile`. A checked change of an approved employer is
  /// staged and posting pauses until the team checks it.
  Future<HiringSaveResult> updateHiringDetails(HiringUpdate update);

  /// `request_employer_review` ("Send again" with no change).
  Future<void> requestEmployerReview();

  /// `withdraw_employer_change` ("Use my old details").
  Future<void> withdrawEmployerChange();

  /// Reference reads (areas and job categories are the same for everyone).
  Future<List<Area>> getAreas();
  Future<List<String>> getCategorySlugs();
}
