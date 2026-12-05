import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/env.dart';
import '../../core/tokens.dart';
import '../../core/typography.dart';
import '../../data/feed/feed_models.dart';
import '../../l10n/app_localizations.dart';

/// The same height for every job, so the block size says nothing about the
/// radius (UX 2.18.7).
const double jobMapHeight = 200;

/// Detail map. An approximate job shows a circle of the server radius around
/// the PUBLISHED centre with no pin; an exact job shows one point. The map is
/// still (no panning) so it never fights the page scroll. If the tiles fail it
/// is replaced by "Map not available." and the text beside it carries the place.
class JobPlaceMap extends StatefulWidget {
  const JobPlaceMap({
    super.key,
    required this.lat,
    required this.lng,
    required this.exposure,
    required this.radiusM,
    required this.spokenLabel,
    this.tileProvider,
  });

  final double lat;
  final double lng;
  final PlaceExposure exposure;
  final int radiusM;

  /// One sentence a screen reader says for the whole map.
  final String spokenLabel;

  /// Tests inject a fake tile source; the app uses the network one.
  final TileProvider? tileProvider;

  @override
  State<JobPlaceMap> createState() => _JobPlaceMapState();
}

class _JobPlaceMapState extends State<JobPlaceMap> {
  int _tileErrors = 0;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    if (_tileErrors >= 3) {
      return Semantics(
        container: true,
        child: SizedBox(
          height: jobMapHeight,
          width: double.infinity,
          child: DecoratedBox(
            decoration: BoxDecoration(color: FmwColors.sage, borderRadius: BorderRadius.circular(FmwRadii.md)),
            child: Center(
              child: Text(l.workerJobMapUnavailable, style: FmwType.body.copyWith(color: FmwColors.ink2)),
            ),
          ),
        ),
      );
    }
    final point = LatLng(widget.lat, widget.lng);
    final approx = widget.exposure == PlaceExposure.approx;
    return Semantics(
      container: true,
      label: widget.spokenLabel,
      excludeSemantics: true,
      child: SizedBox(
        height: jobMapHeight,
        width: double.infinity,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(FmwRadii.md),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: FmwColors.skeleton),
              FlutterMap(
                options: MapOptions(
                  initialCenter: point,
                  initialZoom: approx ? 14 : 15,
                  backgroundColor: Colors.transparent,
                  interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
                ),
                children: [
                  TileLayer(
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
                  if (approx)
                    CircleLayer(
                      circles: [
                        CircleMarker(
                          point: point,
                          radius: widget.radiusM.toDouble(),
                          useRadiusInMeter: true,
                          color: FmwColors.lime.withValues(alpha: 0.35),
                          borderColor: FmwColors.ink,
                          borderStrokeWidth: 2,
                        ),
                      ],
                    )
                  else
                    MarkerLayer(
                      markers: [
                        Marker(
                          point: point,
                          width: 24,
                          height: 24,
                          child: const DecoratedBox(
                            decoration: BoxDecoration(
                              color: FmwColors.ink,
                              shape: BoxShape.circle,
                              border: Border.fromBorderSide(BorderSide(color: FmwColors.card, width: 3)),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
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
    );
  }
}
