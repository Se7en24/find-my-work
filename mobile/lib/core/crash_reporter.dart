import 'dart:ui' show ErrorCallback, PlatformDispatcher;

import 'package:flutter/foundation.dart';

import 'safe_report.dart';

/// Where every uncaught error in the app is sent.
///
/// Slice 0 wires the hook, not a vendor. A real tool (Sentry, Firebase
/// Crashlytics) is a one-file swap: implement [CrashReporter] and pass it to
/// [installCrashHandlers] in `main.dart`. Until then errors stay on the device
/// ([LogCrashReporter]); nothing is sent anywhere.
///
/// Privacy rule for any future reporter (DPDP, ARCHITECTURE 5): never attach
/// phone numbers, names, messages or exact locations; use the pseudonymous user
/// id at most; analytics stay opt-in and off by default.
abstract interface class CrashReporter {
  void recordError(
    Object error,
    StackTrace? stack, {
    required String source,
    bool fatal = false,
  });
}

/// One captured error, kept in memory for a debug screen or a test.
@immutable
class CrashRecord {
  const CrashRecord({
    required this.at,
    required this.source,
    required this.fatal,
    required this.error,
    this.stack,
  });

  final DateTime at;
  final String source;
  final bool fatal;
  final String error;
  final String? stack;
}

/// Pilot-phase reporter: logs to the console and keeps the last [maxKept]
/// errors in memory. Sends nothing off the device.
class LogCrashReporter implements CrashReporter {
  LogCrashReporter({this.maxKept = 20});

  final int maxKept;
  final List<CrashRecord> _records = <CrashRecord>[];

  List<CrashRecord> get records => List<CrashRecord>.unmodifiable(_records);

  @override
  void recordError(
    Object error,
    StackTrace? stack, {
    required String source,
    bool fatal = false,
  }) {
    _records.add(
      CrashRecord(
        at: DateTime.now(),
        source: source,
        fatal: fatal,
        error: error.toString(),
        stack: stack?.toString(),
      ),
    );
    if (_records.length > maxKept) {
      _records.removeRange(0, _records.length - maxKept);
    }
    // debugPrint also prints in release builds (logcat), so debug only.
    if (kDebugMode) {
      debugPrint('[crash:$source${fatal ? ':fatal' : ''}] $error');
    }
  }
}

/// Routes Flutter framework errors and uncaught platform errors to [reporter].
///
/// The raw exception never leaves the handler: it is reduced with
/// [sanitizeError] (runtime type, or the code of an `ApiError`) before it goes
/// to the reporter or to the console, because messages and widget descriptions
/// can carry a phone number, a name or a date of birth (PII_SECURITY_NOTES
/// F-03, F-14). The stack trace (file paths) is kept. Nothing is printed in
/// release builds.
///
/// Returns a function that restores the previous handlers (used by tests).
VoidCallback installCrashHandlers(CrashReporter reporter) {
  final FlutterExceptionHandler? previousFlutter = FlutterError.onError;
  final ErrorCallback? previousPlatform = PlatformDispatcher.instance.onError;

  FlutterError.onError = (FlutterErrorDetails details) {
    final Object safe = sanitizeError(details.exception);
    reporter.recordError(safe, details.stack, source: 'flutter');
    if (kDebugMode) debugPrint('[flutter] $safe ${details.stack ?? ''}');
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    reporter.recordError(sanitizeError(error), stack, source: 'platform', fatal: true);
    return true;
  };

  return () {
    FlutterError.onError = previousFlutter;
    PlatformDispatcher.instance.onError = previousPlatform;
  };
}
