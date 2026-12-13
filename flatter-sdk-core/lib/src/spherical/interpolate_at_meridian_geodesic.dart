import '../features/geo_point.dart';
import 'spherical.dart';

GeoPoint interpolateAtMeridianGeodesic(
    GeoPointInterface from, GeoPointInterface to) {
  final fromPositive = from.longitude >= 0;
  var low = 0.0;
  var high = 1.0;
  for (var iteration = 0; iteration < 50 && high - low > 1e-10; iteration++) {
    final mid = (low + high) / 2;
    final point = Spherical.interpolate(from: from, to: to, fraction: mid);
    final lng = point.longitude;
    final normalized = lng > 180
        ? lng - 360
        : lng <= -180
            ? lng + 360
            : lng;
    if ((normalized >= 0) == fromPositive) {
      low = mid;
    } else {
      high = mid;
    }
  }
  return Spherical.interpolate(from: from, to: to, fraction: (low + high) / 2)
      .copy(longitude: fromPositive ? 180 : -180);
}
