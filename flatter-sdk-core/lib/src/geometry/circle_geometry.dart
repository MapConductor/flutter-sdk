import 'dart:math' as math;

import '../features/geo_point.dart';
import '../projection/earth.dart';
import '../spherical/spherical.dart';

const DEFAULT_CIRCLE_SEGMENTS = 128;

List<GeoPointInterface> circleToRing({
  required GeoPointInterface center,
  required double radiusMeters,
  required bool geodesic,
  int segments = DEFAULT_CIRCLE_SEGMENTS,
}) {
  if (radiusMeters <= 0 || segments < 3) return [];
  if (geodesic) {
    return List.generate(segments, (i) {
      final point = Spherical.computeOffset(
          origin: center,
          distance: radiusMeters,
          heading: 360.0 * i / segments);
      final delta = (point.longitude - center.longitude + 180) % 360 - 180;
      return GeoPoint(
          latitude: point.latitude, longitude: center.longitude + delta);
    });
  }
  const metersPerDegree = Earth.CIRCUMFERENCE_METERS / 360;
  final correction = math.max(math.cos(toRadians(center.latitude)), 1e-6);
  return List.generate(segments, (i) {
    final angle = 2 * math.pi * i / segments;
    return GeoPoint(
      latitude:
          (center.latitude + radiusMeters / metersPerDegree * math.cos(angle))
              .clamp(-90.0, 90.0),
      longitude: center.longitude +
          radiusMeters / (metersPerDegree * correction) * math.sin(angle),
    );
  });
}
