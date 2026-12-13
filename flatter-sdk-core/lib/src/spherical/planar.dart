import '../features/geo_point.dart';
import 'create_linear_interpolate_points.dart';
import 'point_on_linear_line_or_null.dart';

abstract final class Planar {
  static GeoPoint interpolate({
    required GeoPointInterface from,
    required GeoPointInterface to,
    required double fraction,
  }) {
    final fromAltitude = from.altitude;
    final toAltitude = to.altitude;
    final altitude = fromAltitude != null && toAltitude != null
        ? fromAltitude + fraction * (toAltitude - fromAltitude)
        : fromAltitude ?? toAltitude ?? 0;
    final longitude = from.longitude +
        fraction * shortLongitudeDifference(to.longitude - from.longitude);
    return GeoPoint(
      latitude: from.latitude + fraction * (to.latitude - from.latitude),
      longitude: ((longitude + 180).remainder(360) + 360).remainder(360) - 180,
      altitude: altitude,
    );
  }

  static List<GeoPointInterface> createInterpolatePoints(
          List<GeoPointInterface> points,
          {double maxSegmentLength = 10000}) =>
      densifyAlongStraightLine(points, maxSegmentLength);

  static (GeoPointInterface, double)? pointOnLineOrNull({
    required GeoPointInterface from,
    required GeoPointInterface to,
    required GeoPointInterface position,
    required double thresholdMeters,
  }) =>
      linearPointOnLineOrNull(from, to, position, thresholdMeters);
}

double shortLongitudeDifference(double difference) {
  if (difference > 180) return difference - 360;
  if (difference < -180) return difference + 360;
  return difference;
}
