import 'dart:ui' show ErrorCallback, PlatformDispatcher;

import 'package:flutter/foundation.dart';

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
    debugPrint('[crash:$source${fatal ? ':fatal' : ''}] $error');
  }
}

/// Routes Flutter framework errors and uncaught platform errors to [reporter].
///
/// Returns a function that restores the previous handlers (used by tests).
VoidCallback installCrashHandlers(CrashReporter reporter) {
  final FlutterExceptionHandler? previousFlutter = FlutterError.onError;
  final ErrorCallback? previousPlatform = PlatformDispatcher.instance.onError;

  FlutterError.onError = (FlutterErrorDetails details) {
    reporter.recordError(details.exception, details.stack, source: 'flutter');
    FlutterError.presentError(details);
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    reporter.recordError(error, stack, source: 'platform', fatal: true);
    return true;
  };

  return () {
    FlutterError.onError = previousFlutter;
    PlatformDispatcher.instance.onError = previousPlatform;
  };
}
