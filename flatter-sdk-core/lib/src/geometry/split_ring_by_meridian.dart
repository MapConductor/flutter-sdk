import '../features/geo_point.dart';
import '../spherical/split_by_meridian.dart';

List<List<GeoPointInterface>> splitRingByMeridian(List<GeoPointInterface> ring,
    {required bool geodesic}) {
  if (ring.length < 3) return ring.isEmpty ? [] : [ring];
  for (int i = 0; i < ring.length; i++) {
    if ((ring[(i + 1) % ring.length].longitude - ring[i].longitude).abs() <=
        180) continue;
    final rotated = [...ring.skip(i + 1), ...ring.take(i + 1)];
    final parts =
        splitByMeridian([...rotated, rotated.first], geodesic: geodesic);
    if (parts.length < 2) return parts;
    return [
      [...parts.last, ...parts.first.skip(1)],
      ...parts.sublist(1, parts.length - 1)
    ];
  }
  return [ring];
}
