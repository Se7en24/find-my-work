import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../app/router.dart';
import '../../app/session.dart';
import '../../core/app_config.dart';
import '../../core/env.dart';
import '../../core/icons.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/identity/models.dart';
import '../../l10n/app_localizations.dart';
import '../../widgets/fmw_button.dart';
import '../../widgets/fmw_ink_well.dart';
import '../../widgets/onboarding_scaffold.dart';
import '../profile/profile_rules.dart';

/// Centre of Kottayam town (matches the seeded area).
const LatLng kottayamCentre = LatLng(9.5916, 76.5222);

/// The map can be browsed over Kerala; only the pilot area can be confirmed
/// (the server refuses a pin outside get_public_config.location.pilot_bbox).
final LatLngBounds keralaBounds = LatLngBounds(const LatLng(8.17, 74.85), const LatLng(12.80, 77.45));

/// How far each nudge button moves the pin, in metres.
const double nudgeMetres = 50;

/// E19 pin picker: a map with a fixed pin in the middle; dragging moves the
/// map. No address search and no geocoding. OpenStreetMap public tiles are for
/// development only (see [Env.mapTileUrl]); if tiles do not load the user can
/// still pick an area, and the rest of the app is unaffected.
class PinPickerScreen extends ConsumerStatefulWidget {
  const PinPickerScreen({super.key, this.initial, this.tileProvider});

  final GeoPoint? initial;

  /// Tests pass a fake provider; the app uses the default network provider.
  final TileProvider? tileProvider;

  @override
  ConsumerState<PinPickerScreen> createState() => _PinPickerScreenState();
}

class _PinPickerScreenState extends ConsumerState<PinPickerScreen> {
  final MapController _controller = MapController();
  late LatLng _centre = widget.initial == null ? kottayamCentre : LatLng(widget.initial!.lat, widget.initial!.lng);
  double _zoom = 15;
  bool _nudging = false;
  int _tileErrors = 0;
  int _layerKey = 0;

  bool get _tilesFailed => _tileErrors >= 3;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _moveTo(LatLng c, {double? zoom}) {
    _controller.move(c, zoom ?? _controller.camera.zoom);
    setState(() => _centre = c);
  }

  void _nudge(double dNorthMetres, double dEastMetres) {
    const mPerDeg = 111320.0;
    final lat = _centre.latitude + dNorthMetres / mPerDeg;
    final lng = _centre.longitude + dEastMetres / (mPerDeg * math.cos(_centre.latitude * math.pi / 180));
    _moveTo(LatLng(lat, lng));
  }

  void _zoomBy(double d) {
    final z = (_controller.camera.zoom + d).clamp(8.0, 18.0);
    _controller.move(_controller.camera.center, z);
    setState(() => _zoom = z);
  }

  Future<void> _chooseArea() async {
    final a = await context.push<Area>(Routes.area);
    if (a != null && mounted) _moveTo(LatLng(a.centre.lat, a.centre.lng));
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final areas = ref.watch(areasProvider).value ?? const <Area>[];
    final bounds = ref.watch(publicConfigProvider).value?.bounds ?? PilotBounds.fallback;
    final point = GeoPoint(_centre.latitude, _centre.longitude);
    final inside = bounds.contains(point);
    final near = nearestArea(areas, point)?.name ?? AppConfig.area;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final mapHeight = (MediaQuery.sizeOf(context).height * (scale > 1.5 ? 0.22 : 0.38)).clamp(160.0, 420.0);

    return OnboardingScaffold(
      title: l.pinTitle,
      onBack: () => context.pop(),
      primaryLabel: l.pinConfirm,
      onPrimary: inside ? () => context.pop(point) : null,
      disabledReason: l.pinFar(AppConfig.area, AppConfig.appName),
      children: [
        Text(l.pinHelp, style: FmwType.body),
        const SizedBox(height: FmwSpacing.s3),
        SizedBox(
          height: mapHeight,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(FmwRadii.md),
            child: Stack(
              fit: StackFit.expand,
              children: [
                const ColoredBox(color: FmwColors.skeleton),
                Center(child: Text(l.pinLoading, style: FmwType.secondary)),
                Semantics(
                  label: l.pinSemantics(near),
                  liveRegion: true,
                  child: ExcludeSemantics(
                    child: FlutterMap(
                      mapController: _controller,
                      options: MapOptions(
                        initialCenter: _centre,
                        initialZoom: _zoom,
                        minZoom: 8,
                        maxZoom: 18,
                        backgroundColor: Colors.transparent,
                        cameraConstraint: CameraConstraint.contain(bounds: keralaBounds),
                        interactionOptions: const InteractionOptions(
                          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                        ),
                        onPositionChanged: (camera, _) {
                          if (camera.center != _centre || camera.zoom != _zoom) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) {
                                setState(() {
                                  _centre = camera.center;
                                  _zoom = camera.zoom;
                                });
                              }
                            });
                          }
                        },
                      ),
                      children: [
                        TileLayer(
                          key: ValueKey(_layerKey),
                          urlTemplate: Env.mapTileUrl,
                          userAgentPackageName: Env.tileUserAgentPackage,
                          tileProvider: widget.tileProvider,
                          errorTileCallback: (tile, error, stack) {
                            if (_tileErrors < 3) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (mounted) setState(() => _tileErrors++);
                              });
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                // The pin is fixed in the middle; its tip is the centre.
                const Center(
                  child: Padding(
                    padding: EdgeInsets.only(bottom: 36),
                    child: Icon(FmwIcons.mapPin, size: 36, color: FmwColors.danger),
                  ),
                ),
                Positioned(
                  right: FmwSpacing.s2,
                  top: FmwSpacing.s2,
                  child: Column(
                    children: [
                      _RoundButton(icon: FmwIcons.plus, label: l.pinZoomIn, onTap: () => _zoomBy(1)),
                      const SizedBox(height: FmwSpacing.s2),
                      _RoundButton(icon: FmwIcons.minus, label: l.pinZoomOut, onTap: () => _zoomBy(-1)),
                    ],
                  ),
                ),
                // OpenStreetMap licence: attribution must stay visible.
                Positioned(
                  left: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(color: Color(0xCCFFFFFF)),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: FmwSpacing.s2, vertical: 2),
                      child: Text(l.mapAttribution, style: FmwType.caption.copyWith(color: FmwColors.ink)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: FmwSpacing.s2),
        if (_tilesFailed) ...[
          Text(l.pinTilesFail, style: FmwType.body.copyWith(color: FmwColors.danger)),
          Align(
            alignment: Alignment.centerLeft,
            child: FmwButton(
              label: l.commonRetry,
              kind: FmwButtonKind.text,
              expand: false,
              onPressed: () => setState(() {
                _tileErrors = 0;
                _layerKey++;
              }),
            ),
          ),
        ],
        Text(l.pinNear(near), style: FmwType.bodyStrong),
        if (!inside)
          Text(l.pinFar(AppConfig.area, AppConfig.appName), style: FmwType.secondary.copyWith(color: FmwColors.danger)),
        const SizedBox(height: FmwSpacing.s2),
        Align(
          alignment: Alignment.centerLeft,
          child: FmwButton(
            label: l.pinNudge,
            kind: FmwButtonKind.secondary,
            expand: false,
            onPressed: () => setState(() => _nudging = !_nudging),
          ),
        ),
        if (_nudging) ...[
          const SizedBox(height: FmwSpacing.s2),
          Wrap(
            spacing: FmwSpacing.s2,
            runSpacing: FmwSpacing.s2,
            children: [
              _RoundButton(icon: FmwIcons.arrowUp, label: l.pinMoveNorth, onTap: () => _nudge(nudgeMetres, 0)),
              _RoundButton(icon: FmwIcons.arrowDown, label: l.pinMoveSouth, onTap: () => _nudge(-nudgeMetres, 0)),
              _RoundButton(icon: FmwIcons.arrowRight, label: l.pinMoveEast, onTap: () => _nudge(0, nudgeMetres)),
              _RoundButton(icon: FmwIcons.arrowLeft, label: l.pinMoveWest, onTap: () => _nudge(0, -nudgeMetres)),
            ],
          ),
        ],
        FmwButton(label: l.pinChooseArea, kind: FmwButtonKind.text, expand: false, onPressed: _chooseArea),
      ],
    );
  }
}

/// A 48 dp icon button with a spoken label (zoom and nudge controls).
class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: FmwInkWell(
        onTap: onTap,
        radius: FmwRadii.md,
        overlay: FmwColors.pressOverlayOnLight,
        builder: (context, _) => Container(
          width: FmwSizes.tapTarget,
          height: FmwSizes.tapTarget,
          decoration: BoxDecoration(
            color: FmwColors.card,
            borderRadius: BorderRadius.circular(FmwRadii.md),
            border: Border.all(color: FmwColors.edge, width: FmwBorders.control),
          ),
          child: Icon(icon, size: FmwSizes.icon, color: FmwColors.ink),
        ),
      ),
    );
  }
}
