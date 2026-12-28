import '../data/identity/api_error.dart';
import 'crash_reporter.dart';

/// Stand-in for an unexpected error when it goes to a crash reporter. Carries
/// the error TYPE only, because the original message could contain a phone
/// number, a name or a location (D20 rule, BACKLOG S1-57).
class SanitizedError implements Exception {
  const SanitizedError(this.type);
  final String type;

  @override
  String toString() => 'SanitizedError($type)';
}

/// The only way screens and controllers report a caught error. [ApiError]
/// already prints safely (code and hint only); anything else is reduced to its
/// runtime type. The stack trace is kept (file paths only).
void reportCaught(CrashReporter reporter, Object error, StackTrace? stack, {required String source}) {
  reporter.recordError(sanitizeError(error), stack, source: source);
}

/// Reduces any error to something safe to store or print: an [ApiError] (code
/// and hint only, by construction) is kept; everything else becomes a
/// [SanitizedError] with the runtime type. The original message is dropped.
Object sanitizeError(Object error) => error is ApiError ? error : SanitizedError(error.runtimeType.toString());
