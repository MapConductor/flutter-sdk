import 'dart:math';
import '../features/geo_point.dart';

bool _same(GeoPointInterface a, GeoPointInterface b) =>
    a.latitude == b.latitude && a.longitude == b.longitude;
List<GeoPointInterface> dropClosingPoint(List<GeoPointInterface> points) =>
    points.length >= 2 && _same(points.first, points.last)
        ? points.sublist(0, points.length - 1)
        : points;

int? extremeVertexIndex(List<GeoPointInterface> ring, {required bool isTop}) {
  if (ring.isEmpty) return null;
  var best = 0;
  for (final (i, p) in ring.indexed) {
    final q = ring[best];
    if (p.latitude == q.latitude
        ? p.longitude > q.longitude
        : isTop
            ? p.latitude > q.latitude
            : p.latitude < q.latitude) best = i;
  }
  return best;
}

typedef EastCrossing = ({int edgeIndex, double x, double t});
// Half-open intervals count a shared vertex just once.
Iterable<EastCrossing> _crossings(List<GeoPointInterface> ring, double lat) sync* {
  for (final (i, a) in ring.indexed) {
    final b = ring[(i + 1) % ring.length];
    if ((a.latitude > lat) == (b.latitude > lat)) continue;
    final t = (lat - a.latitude) / (b.latitude - a.latitude);
    yield (
      edgeIndex: i,
      x: a.longitude + t * (b.longitude - a.longitude),
      t: t
    );
  }
}

EastCrossing? firstEastCrossing(List<GeoPointInterface> ring, double fromLat, double fromLng) {
  EastCrossing? best;
  for (final c in _crossings(ring, fromLat)) {
    if (c.x > fromLng && (best == null || c.x < best.x)) best = c;
  }
  return best;
}

bool horizontalSegmentIntersectsRing(
    List<GeoPointInterface> ring, double lat, double x0, double x1,
    {GeoPointInterface? skipVertex}) {
  final lo = min(x0, x1), hi = max(x0, x1);
  return _crossings(ring, lat).any((c) =>
      c.x > lo &&
      c.x < hi &&
      (skipVertex == null || (c.x - skipVertex.longitude).abs() >= 1e-12));
}

List<GeoPointInterface> walkForward(List<GeoPointInterface> ring, int from, int to) => from <= to
    ? ring.sublist(from, to + 1)
    : [...ring.skip(from), ...ring.take(to + 1)];
List<GeoPointInterface> holeChain(List<GeoPointInterface> hole, int from, int to) => walkForward(hole, from, to);
double meanLng(List<GeoPointInterface> chain) {
  if (chain.isEmpty) return double.negativeInfinity;
  final points = chain.length <= 2 ? chain : chain.sublist(1, chain.length - 1);
  return points.fold<double>(0, (s, p) => s + p.longitude) / points.length;
}

List<GeoPointInterface> dedupeConsecutive(List<GeoPointInterface> ring) {
  final result = <GeoPointInterface>[];
  for (final p in ring) {
    if (result.isEmpty || !_same(result.last, p)) result.add(p);
  }
  return dropClosingPoint(result);
}

bool evenOddContains(List<GeoPointInterface> ring, double lat, double lng) {
  var inside = false;
  for (final (i, a) in ring.indexed) {
    final b = ring[(i + ring.length - 1) % ring.length];
    if ((a.latitude > lat) != (b.latitude > lat) &&
        lng <
            a.longitude +
                (lat - a.latitude) /
                    (b.latitude - a.latitude) *
                    (b.longitude - a.longitude)) inside = !inside;
  }
  return inside;
}
