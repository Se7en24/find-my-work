import 'dart:ui';

import 'package:find_my_work/core/crash_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LogCrashReporter', () {
    test('keeps only the last maxKept records', () {
      final LogCrashReporter reporter = LogCrashReporter(maxKept: 3);
      for (int i = 0; i < 5; i++) {
        reporter.recordError(Exception('e$i'), null, source: 'test');
      }
      expect(reporter.records.length, 3);
      expect(reporter.records.first.error, contains('e2'));
      expect(reporter.records.last.error, contains('e4'));
    });

    test('records fatal flag and source', () {
      final LogCrashReporter reporter = LogCrashReporter();
      reporter.recordError(StateError('boom'), StackTrace.current, source: 'platform', fatal: true);
      expect(reporter.records.single.fatal, isTrue);
      expect(reporter.records.single.source, 'platform');
      expect(reporter.records.single.stack, isNotNull);
    });
  });

  group('installCrashHandlers', () {
    late FlutterExceptionHandler? savedFlutter;
    late ErrorCallback? savedPlatform;

    setUp(() {
      savedFlutter = FlutterError.onError;
      savedPlatform = PlatformDispatcher.instance.onError;
    });

    tearDown(() {
      FlutterError.onError = savedFlutter;
      PlatformDispatcher.instance.onError = savedPlatform;
    });

    test('routes framework and platform errors to the reporter', () {
      final LogCrashReporter reporter = LogCrashReporter();
      final VoidCallback restore = installCrashHandlers(reporter);

      FlutterError.onError!(FlutterErrorDetails(exception: Exception('framework')));
      final bool handled = PlatformDispatcher.instance.onError!(Exception('platform'), StackTrace.current);

      expect(handled, isTrue);
      expect(reporter.records.map((CrashRecord r) => r.source), <String>['flutter', 'platform']);
      expect(reporter.records.last.fatal, isTrue);

      restore();
      expect(FlutterError.onError, savedFlutter);
      expect(PlatformDispatcher.instance.onError, savedPlatform);
    });
  });
}
