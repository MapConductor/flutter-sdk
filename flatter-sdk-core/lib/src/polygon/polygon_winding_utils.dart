import '../features/geo_point.dart';

double polygonSignedArea(List<GeoPointInterface> ring) {
  if (ring.length < 3) return 0;
  double sum = 0;
  for (int i = 0; i < ring.length; i++) {
    final a = ring[i], b = ring[(i + 1) % ring.length];
    sum += a.longitude * b.latitude - b.longitude * a.latitude;
  }
  return sum / 2;
}

List<GeoPointInterface> ensureCounterClockwise(List<GeoPointInterface> ring) =>
    polygonSignedArea(ring) >= 0 ? ring : ring.reversed.toList();
List<GeoPointInterface> ensureClockwiseRing(List<GeoPointInterface> ring) =>
    polygonSignedArea(ring) <= 0 ? ring : ring.reversed.toList();
