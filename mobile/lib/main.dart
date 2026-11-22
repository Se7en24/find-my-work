import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/crash_reporter.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Slice 0: errors stay on the device. Swap LogCrashReporter for a vendor
  // reporter (after the founder picks one and approves the package) here.
  installCrashHandlers(LogCrashReporter());
  runApp(const ProviderScope(child: FmwApp()));
}
