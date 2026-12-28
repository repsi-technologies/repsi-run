import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../models/run.dart';

/// The route on OpenStreetMap: free, no API key, light personal use only.
class RouteMap extends StatefulWidget {
  const RouteMap({super.key, required this.points, this.follow = false});

  final List<TrackPoint> points;

  /// Keep the latest position in view, as during a run.
  final bool follow;

  @override
  State<RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<RouteMap> {
  final MapController _map = MapController();
  bool _ready = false;

  @override
  void didUpdateWidget(RouteMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.follow || !_ready || widget.points.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.points.isEmpty) return;
      final last = widget.points.last;
      _map.move(LatLng(last.lat, last.lng), _map.camera.zoom);
    });
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.points.isEmpty) {
      _ready = false;
      return const Card(child: Center(child: Text('The map appears once GPS finds you.')));
    }

    final segments = <int, List<LatLng>>{};
    final all = <LatLng>[];
    for (final p in widget.points) {
      final position = LatLng(p.lat, p.lng);
      all.add(position);
      (segments[p.segment] ??= <LatLng>[]).add(position);
    }

    return ClipRRect(
      borderRadius: cardRadius,
      child: FlutterMap(
        mapController: _map,
        options: widget.follow
            ? MapOptions(initialCenter: all.last, initialZoom: 16, onMapReady: () => _ready = true)
            : MapOptions(
                initialCameraFit: CameraFit.bounds(
                  bounds: LatLngBounds.fromPoints(all),
                  padding: const EdgeInsets.all(32),
                  maxZoom: 17,
                ),
                onMapReady: () => _ready = true,
              ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.repsi.repsi_run',
          ),
          PolylineLayer(
            polylines: [
              for (final line in segments.values)
                if (line.length > 1)
                  Polyline(
                    points: line,
                    strokeWidth: 5,
                    color: routeColor,
                    borderStrokeWidth: 2,
                    borderColor: Colors.white,
                  ),
            ],
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: all.last,
                width: 18,
                height: 18,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: routeColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                  ),
                ),
              ),
            ],
          ),
          const Align(
            alignment: Alignment.bottomRight,
            child: Padding(
              padding: EdgeInsets.all(8),
              child: DecoratedBox(
                decoration: BoxDecoration(color: Color(0xE6FFFFFF), borderRadius: tileRadius),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  child: Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(fontSize: 10, color: ink),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
