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
  final safe = error is Exception && error.toString().startsWith('ApiError(')
      ? error
      : SanitizedError(error.runtimeType.toString());
  reporter.recordError(safe, stack, source: source);
}
