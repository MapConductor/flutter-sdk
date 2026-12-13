import '../features/geo_point.dart';
import 'planar.dart';

GeoPoint interpolateAtMeridianLinear(
    GeoPointInterface from, GeoPointInterface to) {
  final meridian = from.longitude >= 0 ? 180.0 : -180.0;
  final difference = shortLongitudeDifference(to.longitude - from.longitude);
  final fraction = difference == 0
      ? 0.0
      : ((meridian - from.longitude) / difference).clamp(0.0, 1.0);
  return Planar.interpolate(from: from, to: to, fraction: fraction)
      .copy(longitude: meridian);
}
