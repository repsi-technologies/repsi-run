import 'dart:math' as math;

/// Great-circle distance between two coordinates, in metres.
double haversineMeters(double lat1, double lng1, double lat2, double lng2) {
  const earthRadius = 6371008.8;
  final dLat = _radians(lat2 - lat1);
  final dLng = _radians(lng2 - lng1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_radians(lat1)) *
          math.cos(_radians(lat2)) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  return 2 * earthRadius * math.asin(math.min(1.0, math.sqrt(a)));
}

double _radians(double degrees) => degrees * math.pi / 180;
