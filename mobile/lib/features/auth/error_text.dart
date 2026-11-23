import '../../data/identity/api_error.dart';
import '../../l10n/app_localizations.dart';

/// "0:42" under two minutes, then "15 minutes", then "2 hours" (copy table
/// placeholder `{time}`). Rounds up so the text never says 0 while waiting.
String timeLeftText(AppLocalizations l, Duration d) {
  final secs = d.inMilliseconds <= 0 ? 0 : (d.inMilliseconds / 1000).ceil();
  if (secs < 120) {
    final m = secs ~/ 60;
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }
  final mins = (secs / 60).ceil();
  if (mins < 120) return l.timeMinutes(mins);
  return l.timeHours((mins / 60).ceil());
}

/// General user message for a failed call that has no field of its own.
/// [kind] picks the wording that matches what the user is looking at.
enum ErrorContext { general, code, load }

String errorMessage(AppLocalizations l, ApiError e, {ErrorContext context = ErrorContext.general}) {
  switch (e.code) {
    case ApiErrorCode.network:
      return switch (context) {
        ErrorContext.code => l.otpOffline,
        ErrorContext.load => l.loadErrorOffline,
        ErrorContext.general => l.commonNoInternetKept,
      };
    case ApiErrorCode.accountInactive:
      return l.errAccountInactive;
    case ApiErrorCode.rateLimited:
      return l.errRateLimited;
    case ApiErrorCode.versionMismatch:
      return l.consentStale;
    default:
      return switch (context) {
        ErrorContext.code => l.otpServerError,
        ErrorContext.load => l.loadErrorServer,
        ErrorContext.general => l.commonServerError,
      };
  }
}
