import '../features/geo_point.dart';
import 'polygon_hole_split_helpers.dart';
import 'polygon_winding_utils.dart';

typedef PieceSplitResult = ({List<GeoPointInterface> ringA, List<GeoPointInterface> ringB, double bridgeSpan});
GeoPointInterface mirrorLngPoint(GeoPointInterface point) => GeoPoint(
    latitude: point.latitude,
    longitude: -point.longitude,
    altitude: point.altitude ?? 0);
(List<GeoPointInterface>, List<GeoPointInterface>)? splitPiece(List<GeoPointInterface> piece, List<GeoPointInterface> hole, List<List<GeoPointInterface>> otherHoles) {
  List<GeoPointInterface> mirror(List<GeoPointInterface> r) => r.reversed.map(mirrorLngPoint).toList();
  final east = splitPieceEast(piece, hole, otherHoles);
  final west = splitPieceEast(mirror(piece), mirror(hole),
      [for (final h in otherHoles) h.map(mirrorLngPoint).toList()]);
  // Prefer short spans to avoid crossing the antimeridian in the renderer.
  if (east != null && (west == null || east.bridgeSpan <= west.bridgeSpan))
    return (east.ringA, east.ringB);
  return west == null ? null : (mirror(west.ringA), mirror(west.ringB));
}

PieceSplitResult? splitPieceEast(List<GeoPointInterface> piece, List<GeoPointInterface> hole, List<List<GeoPointInterface>> otherHoles) {
  final outer = ensureCounterClockwise(piece);
  if (hole.length < 3) return null;
  final i = extremeVertexIndex(hole, isTop: true)!,
      j = extremeVertexIndex(hole, isTop: false)!;
  if (i == j) return null;
  final a = hole[i], b = hole[j];
  final c1 = firstEastCrossing(outer, a.latitude, a.longitude),
      c2 = firstEastCrossing(outer, b.latitude, b.longitude);
  if (c1 == null || c2 == null) return null;
  for (final (p, c) in [(a, c1), (b, c2)]) {
    if (otherHoles.any((h) =>
            horizontalSegmentIntersectsRing(h, p.latitude, p.longitude, c.x)) ||
        horizontalSegmentIntersectsRing(hole, p.latitude, p.longitude, c.x,
            skipVertex: p)) return null;
  }
  final augmented = <GeoPointInterface>[];
  int top = -1, bottom = -1;
  for (final (k, p) in outer.indexed) {
    augmented.add(p);
    final inserts = [
      if (c1.edgeIndex == k) (c1, a, true),
      if (c2.edgeIndex == k) (c2, b, false)
    ]..sort((a, b) => a.$1.t.compareTo(b.$1.t));
    for (final (c, v, isTop) in inserts) {
      if (isTop) {
        top = augmented.length;
      } else {
        bottom = augmented.length;
      }
      augmented.add(GeoPoint.fromLatLong(v.latitude, c.x));
    }
  }
  final f = holeChain(hole, i, j), g = holeChain(hole, j, i);
  final forward = meanLng(f) >= meanLng(g.reversed.toList());
  final ringA = dedupeConsecutive(
      [...walkForward(augmented, bottom, top), ...(forward ? f : g.reversed)]);
  final ringB = dedupeConsecutive(
      [...walkForward(augmented, top, bottom), ...(forward ? g : f.reversed)]);
  if (ringA.length < 3 || ringB.length < 3) return null;
  return (
    ringA: ringA,
    ringB: ringB,
    bridgeSpan: (c1.x - a.longitude).abs() + (c2.x - b.longitude).abs()
  );
}
