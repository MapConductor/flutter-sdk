import '../features/geo_point.dart';
import 'wgs84_geodesic.dart';

(GeoPointInterface, double)? geodesicPointOnLineOrNull(GeoPointInterface from,
    GeoPointInterface to, GeoPointInterface position, double thresholdMeters) {
  final distanceBetween = WGS84Geodesic.computeDistanceBetween;
  if (distanceBetween(from, to) == 0) {
    final distance = distanceBetween(from, position);
    return distance <= thresholdMeters ? (GeoPoint.from(from), distance) : null;
  }
  var left = 0.0;
  var right = 1.0;
  while (right - left > 1e-6) {
    final third = (right - left) / 3;
    final m1 = left + third;
    final m2 = right - third;
    final p1 = WGS84Geodesic.interpolate(from: from, to: to, fraction: m1);
    final p2 = WGS84Geodesic.interpolate(from: from, to: to, fraction: m2);
    if (distanceBetween(p1, position) > distanceBetween(p2, position)) {
      left = m1;
    } else {
      right = m2;
    }
  }
  final fraction = (left + right) / 2;
  if (fraction <= 0 || fraction >= 1) {
    final fromDistance = distanceBetween(from, position);
    final toDistance = distanceBetween(to, position);
    final useFrom = fromDistance <= toDistance;
    final distance = useFrom ? fromDistance : toDistance;
    if (distance > thresholdMeters) return null;
    final point = useFrom ? from : to;
    return (
      GeoPoint(
        latitude: point.latitude,
        longitude: point.longitude,
        altitude:
            point.altitude ?? (useFrom ? to.altitude : from.altitude) ?? 0,
      ),
      distance
    );
  }
  final closest =
      WGS84Geodesic.interpolate(from: from, to: to, fraction: fraction);
  final distance = distanceBetween(closest, position);
  return distance > thresholdMeters ? null : (closest, distance);
}
