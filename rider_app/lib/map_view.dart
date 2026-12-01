import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'api.dart';
import 'session.dart';
import 'theme.dart';
import 'i18n.dart';

/// Map view used on every screen: OpenStreetMap or Google map tiles, whichever the admin picked. Rotation is switched off to keep it simple for riders.
class AppMap extends StatefulWidget {
  final MapController controller;
  final LatLng center;
  final double zoom;
  final List<Marker> markers;
  final List<LatLng> route;
  final VoidCallback? onReady;

  const AppMap({
    super.key,
    required this.controller,
    required this.center,
    this.zoom = 15,
    this.markers = const [],
    this.route = const [],
    this.onReady,
  });

  @override
  State<AppMap> createState() => _AppMapState();
}

class _AppMapState extends State<AppMap> {
  String? _credit; // Google's map-data credit for the area on screen
  Timer? _wait;
  MapCamera? _camera;

  bool get _google => Session.config?.mapProvider == 'google';

  String get _tileUrl {
    final u = Session.config?.tileUrl ?? '';
    return u.isEmpty ? 'https://tile.openstreetmap.org/{z}/{x}/{y}.png' : u;
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  /// Google asks apps to show the copyright for the area being viewed; fetched when the map stops moving.
  void _askCredit() {
    if (!_google) return;
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 800), () async {
      final c = _camera;
      if (c == null || !mounted) return;
      final b = c.visibleBounds;
      try {
        final r = await Api.get('map/attribution?zoom=${c.zoom.round()}&north=${b.north}&south=${b.south}&east=${b.east}&west=${b.west}');
        final t = '${r['text'] ?? ''}';
        if (mounted && t.isNotEmpty && t != _credit) setState(() => _credit = t);
      } catch (_) {
        // keep the plain credit
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final credit = _credit ?? Session.config?.mapAttribution ?? '© OpenStreetMap contributors';
    return FlutterMap(
      mapController: widget.controller,
      options: MapOptions(
        initialCenter: widget.center,
        initialZoom: widget.zoom,
        minZoom: 4,
        maxZoom: 19,
        onMapReady: () {
          widget.onReady?.call();
          _camera = widget.controller.camera;
          _askCredit();
        },
        onPositionChanged: (camera, hasGesture) {
          _camera = camera;
          _askCredit();
        },
        interactionOptions: InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
      ),
      children: [
        TileLayer(
          urlTemplate: _tileUrl,
          // some tile providers spread tiles over a.example.com, b.example.com... ({s} in the address)
          subdomains: _tileUrl.contains('{s}') ? const ['a', 'b', 'c'] : const [],
          // identifies the app to the tile server, as OpenStreetMap's tile policy requires
          userAgentPackageName: 'com.vybetechno.vybe_cabs_rider',
          maxZoom: 19,
          // a tile that failed (weak signal) is tried again when it comes back on screen
          evictErrorTileStrategy: EvictErrorTileStrategy.notVisibleRespectMargin,
          errorTileCallback: (tile, error, stackTrace) => debugPrint('Map tile failed: $error'),
        ),
        if (widget.route.length > 1) PolylineLayer(polylines: [Polyline(points: widget.route, strokeWidth: 5, color: kInk)]),
        MarkerLayer(markers: widget.markers),
        // the map provider's licence requires this credit to stay visible
        Align(
          alignment: Alignment.bottomRight,
          child: Container(
            margin: const EdgeInsets.all(4),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            color: const Color(0xCCFFFFFF),
            child: Text(tr(credit), style: const TextStyle(fontSize: 10, color: kInk)),
          ),
        ),
      ],
    );
  }
}

Marker pinMarker(LatLng point, {required Color color, IconData icon = Icons.location_on}) => Marker(
      point: point,
      width: 44,
      height: 44,
      alignment: Alignment.topCenter,
      child: Icon(icon, color: color, size: 44),
    );

Marker carMarker(LatLng point, {double size = 34, IconData icon = Icons.local_taxi}) => Marker(
      point: point,
      width: size,
      height: size,
      child: Container(
        decoration: BoxDecoration(color: kYellow, shape: BoxShape.circle, border: Border.all(color: kInk, width: 2)),
        child: Icon(icon, color: kInk, size: size * 0.6),
      ),
    );

/// Moves the camera so all points are visible. Safe to call with one point.
void fitPoints(MapController c, List<LatLng> points, {EdgeInsets padding = const EdgeInsets.all(60)}) {
  if (points.isEmpty) return;
  if (points.length == 1) {
    c.move(points.first, 16);
    return;
  }
  c.fitCamera(CameraFit.bounds(bounds: LatLngBounds.fromPoints(points), padding: padding, maxZoom: 17));
}
