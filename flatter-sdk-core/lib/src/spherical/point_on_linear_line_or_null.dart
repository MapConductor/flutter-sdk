import 'dart:math' as math;

import '../features/geo_point.dart';
import 'planar.dart';
import 'spherical.dart' show toRadians;

(GeoPointInterface, double)? linearPointOnLineOrNull(GeoPointInterface from,
    GeoPointInterface to, GeoPointInterface position, double thresholdMeters) {
  final fromLng = from.longitude;
  final toLng = fromLng + shortLongitudeDifference(to.longitude - fromLng);
  var difference = position.longitude - fromLng;
  while (difference > 180) {
    difference -= 360;
  }
  while (difference < -180) {
    difference += 360;
  }
  const metersPerDegLat = 111132.954;
  final metersPerDegLng =
      metersPerDegLat * math.cos(toRadians((from.latitude + to.latitude) / 2));
  final ax = fromLng * metersPerDegLng;
  final ay = from.latitude * metersPerDegLat;
  final sx = toLng * metersPerDegLng - ax;
  final sy = to.latitude * metersPerDegLat - ay;
  final px = (fromLng + difference) * metersPerDegLng;
  final py = position.latitude * metersPerDegLat;
  final lengthSquared = sx * sx + sy * sy;
  final ratio = lengthSquared == 0
      ? 0.0
      : (((px - ax) * sx + (py - ay) * sy) / lengthSquared).clamp(0.0, 1.0);
  final dx = px - (ax + ratio * sx);
  final dy = py - (ay + ratio * sy);
  final distance = math.sqrt(dx * dx + dy * dy);
  if (distance > thresholdMeters) return null;
  return (Planar.interpolate(from: from, to: to, fraction: ratio), distance);
}
