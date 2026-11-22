import 'dart:io';

import 'package:find_my_work/app/app.dart';
import 'package:find_my_work/app/providers.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/core/theme.dart';
import 'package:find_my_work/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fixed clock so mock times ("Today 4 PM") are deterministic.
final DateTime testNow = DateTime(2026, 11, 22, 11, 30);

/// flutter_test renders everything in the Ahem test font unless a font is
/// loaded. Load the real Anek Latin variable font so layout tests use real
/// metrics. Icons stay as boxes (their size is unchanged).
Future<void> loadAnekFont() async {
  final bytes = File('assets/fonts/AnekLatin-Variable.ttf').readAsBytesSync();
  final loader = FontLoader('Anek Latin')..addFont(Future.value(ByteData.sublistView(bytes)));
  await loader.load();
}

Future<ProviderContainer> pumpApp(
  WidgetTester tester, {
  double textScale = 1.0,
  Size size = const Size(360, 800),
  AppMode mode = AppMode.seeker,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
  final container = ProviderContainer(overrides: [nowProvider.overrideWithValue(testNow)]);
  addTearDown(container.dispose);
  if (mode != AppMode.seeker) container.read(modeProvider.notifier).set(mode);
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const FmwApp()));
  await tester.pumpAndSettle();
  return container;
}

/// Wraps a single widget in the themed, localised app chrome.
Widget harness(Widget child, {AppMode mode = AppMode.seeker}) {
  return MaterialApp(
    theme: buildFmwTheme(mode),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  );
}
