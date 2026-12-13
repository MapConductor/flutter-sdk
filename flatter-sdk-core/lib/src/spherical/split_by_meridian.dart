import '../features/geo_point.dart';
import 'create_opposite_meridian_point.dart';
import 'interpolate_at_meridian_geodesic.dart';
import 'interpolate_at_meridian_linear.dart';

List<List<GeoPointInterface>> splitByMeridian(List<GeoPointInterface> points,
    {required bool geodesic}) {
  if (points.isEmpty) return [];
  var fragment = <GeoPointInterface>[points.first];
  final results = [fragment];
  for (final current in points.skip(1)) {
    final previous = fragment.last;
    if ((current.longitude - previous.longitude).abs() > 180) {
      final crossing = geodesic
          ? interpolateAtMeridianGeodesic(previous, current)
          : interpolateAtMeridianLinear(previous, current);
      fragment.add(crossing);
      fragment = [createOppositeMeridianPoint(crossing)];
      results.add(fragment);
    }
    fragment.add(current);
  }
  return results;
}
