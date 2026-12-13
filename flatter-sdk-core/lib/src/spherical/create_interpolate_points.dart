import 'dart:math' as math;

import '../features/geo_point.dart';
import 'wgs84_geodesic.dart';

typedef PathInterpolator = GeoPoint Function({
  required GeoPointInterface from,
  required GeoPointInterface to,
  required double fraction,
});

List<GeoPointInterface> densifyAlongGeodesic(List<GeoPointInterface> points,
        // Maximum segment length in metres.
        [double maxSegmentLength = 10000.0]) =>
    densifyPath(points, maxSegmentLength, WGS84Geodesic.interpolate);

List<GeoPointInterface> densifyPath(List<GeoPointInterface> points,
    double maxSegmentLength, PathInterpolator interpolate) {
  if (maxSegmentLength <= 0 || maxSegmentLength.isNaN) {
    throw ArgumentError.value(maxSegmentLength, 'maxSegmentLength');
  }
  final result = <GeoPointInterface>[points.first];
  for (var i = 1; i < points.length; i++) {
    final from = points[i - 1];
    final to = points[i];
    final distance = WGS84Geodesic.computeDistanceBetween(from, to);
    final segments = math.max(1, (distance / maxSegmentLength).truncate());
    final step = 1 / segments;
    for (var fraction = step; fraction < 1; fraction += step) {
      result.add(interpolate(from: from, to: to, fraction: fraction));
    }
    result.add(to);
  }
  return result;
}
