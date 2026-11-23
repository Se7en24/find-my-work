import 'dart:convert';
import 'dart:typed_data';

import 'package:find_my_work/app/router.dart';
import 'package:find_my_work/app/session.dart';
import 'package:find_my_work/core/env.dart';
import 'package:find_my_work/core/theme.dart';
import 'package:find_my_work/core/mode.dart';
import 'package:find_my_work/data/identity/models.dart';
import 'package:find_my_work/features/map/pin_picker_screen.dart';
import 'package:find_my_work/features/onboarding/area_picker_screen.dart';
import 'package:find_my_work/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'helpers.dart';
import 'support/fakes.dart';

/// A tile provider that never touches the network.
class _Tiles extends TileProvider {
  _Tiles(this.image);
  final ImageProvider image;

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) => image;
}

final Uint8List _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

GeoPoint? _result;

Future<TileProvider> pumpPin(
  WidgetTester t, {
  required ImageProvider image,
  GeoPoint? initial,
  double textScale = 1.0,
}) async {
  t.view.physicalSize = const Size(360, 800);
  t.view.devicePixelRatio = 1.0;
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    t.view.resetPhysicalSize();
    t.view.resetDevicePixelRatio();
    t.platformDispatcher.clearTextScaleFactorTestValue();
  });
  _result = null;
  final tiles = _Tiles(image);
  final fake = FakeBackend(me: testMe());
  final router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () async {
                final p = await context.push<GeoPoint>('/pin', extra: initial);
                _result = p;
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
      GoRoute(path: '/pin', builder: (_, s) => PinPickerScreen(initial: s.extra as GeoPoint?, tileProvider: tiles)),
      GoRoute(path: Routes.area, builder: (_, _) => const AreaPickerScreen()),
    ],
  );
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(fake),
        identityApiProvider.overrideWithValue(fake),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: buildFmwTheme(AppMode.employer),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await t.tap(find.text('open'));
  await t.pumpAndSettle();
  return tiles;
}

void main() {
  setUpAll(loadAnekFont);

  testWidgets('S1-60: opens on Kottayam, one pin, no address search, Confirm returns the pin', (t) async {
    await pumpPin(t, image: MemoryImage(_png));
    expect(find.text('Set your location'), findsOneWidget);
    expect(find.text('Move the map so the pin is on your door.'), findsOneWidget);
    expect(find.text('Near Kottayam'), findsOneWidget);
    expect(find.byType(FlutterMap), findsOneWidget);
    // only the zoom controls are text inputs-free: no search field
    expect(find.byType(TextField), findsNothing);
    await t.tap(find.text('Confirm location'));
    await t.pumpAndSettle();
    expect(_result, isNotNull);
    expect(_result!.lat, closeTo(kottayamCentre.latitude, 0.002));
    expect(_result!.lng, closeTo(kottayamCentre.longitude, 0.002));
  });

  testWidgets('E19: the nudge buttons move the pin 50 m without dragging', (t) async {
    await pumpPin(t, image: MemoryImage(_png));
    await t.tap(find.text('Move pin with buttons'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Move north'));
    await t.pump();
    await t.tap(find.bySemanticsLabel('Move east'));
    await t.pump();
    await t.tap(find.text('Confirm location'));
    await t.pumpAndSettle();
    expect(_result!.lat - kottayamCentre.latitude, closeTo(50 / 111320, 0.0002));
    expect(_result!.lng - kottayamCentre.longitude, greaterThan(0.0003));
  });

  testWidgets('E19: zoom buttons exist with spoken labels and 48 dp targets', (t) async {
    await pumpPin(t, image: MemoryImage(_png));
    for (final label in ['Zoom in', 'Zoom out']) {
      final box = t.getSize(find.bySemanticsLabel(label));
      expect(box.width, greaterThanOrEqualTo(48), reason: label);
      expect(box.height, greaterThanOrEqualTo(48), reason: label);
    }
  });

  testWidgets('S1-63: OpenStreetMap attribution is visible and the tile URL and user agent come from config', (t) async {
    final tiles = await pumpPin(t, image: MemoryImage(_png));
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    final layer = t.widget<TileLayer>(find.byType(TileLayer));
    expect(layer.urlTemplate, Env.mapTileUrl);
    expect(tiles.headers['User-Agent'], contains(Env.tileUserAgentPackage));
  });

  testWidgets('S1-62: tiles that fail show a clear error with Retry and the area fallback', (t) async {
    await pumpPin(t, image: MemoryImage(Uint8List.fromList([1, 2, 3])));
    await t.pump(const Duration(seconds: 1));
    await t.pumpAndSettle();
    expect(find.text('The map did not load. You can choose your area instead.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    // the rest of the screen still works: choose an area and confirm
    await t.tap(find.text('Choose my area instead'));
    await t.pumpAndSettle();
    await t.tap(find.text('Pala'));
    await t.pump();
    await t.tap(find.text('Save area'));
    await t.pumpAndSettle();
    expect(find.text('Near Pala'), findsOneWidget);
    await t.tap(find.text('Confirm location'));
    await t.pumpAndSettle();
    expect(_result!.lat, closeTo(9.7140, 0.002));
  });

  testWidgets('S1-61: a pin outside the pilot area shows the message and cannot be confirmed', (t) async {
    await pumpPin(t, image: MemoryImage(_png), initial: const GeoPoint(10.5, 76.5));
    expect(find.text('This is outside Kottayam. Find My Work works in Kottayam for now.'), findsWidgets);
    await t.tap(find.text('Confirm location'), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(_result, isNull);
  });

  testWidgets('the pin picker lays out at 2.0x text without overflow', (t) async {
    await pumpPin(t, image: MemoryImage(_png), textScale: 2.0);
    await t.tap(find.text('Move pin with buttons'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
