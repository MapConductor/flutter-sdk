import '../utils_domain.dart';
import 'split_ring_by_meridian.dart';
import '../features/geo_point.dart';
import '../spherical/planar.dart';
import '../spherical/split_by_meridian.dart';
import '../spherical/wgs84_geodesic.dart';

List<GeoPointInterface> densifyPolygonRing(
  List<GeoPointInterface> ring, {
  required bool geodesic,
  double maxSegmentLength = 10000,
}) {
  if (ring.isEmpty) return [];
  final densify = geodesic
      ? WGS84Geodesic.createInterpolatePoints
      : Planar.createInterpolatePoints;
  final closed = ring.first.latitude == ring.last.latitude &&
      ring.first.longitude == ring.last.longitude;
  if (closed) return densify(ring, maxSegmentLength: maxSegmentLength);
  return densify([...ring, ring.first], maxSegmentLength: maxSegmentLength)
    ..removeLast();
}

List<List<GeoPointInterface>> buildPolylineSegments(
    List<GeoPointInterface> points,
    {required bool geodesic}) {
  if (points.length < 2) return [];
  return splitByMeridian(
    _densifyAndNormalize(points, geodesic),
    geodesic: geodesic,
  ).where((segment) => segment.length >= 2).toList();
}

class PolygonRings {
  const PolygonRings({required this.outerRings, required this.holeRings});
  final List<List<GeoPointInterface>> outerRings, holeRings;
}

List<GeoPointInterface> _unwrapContinuous(List<GeoPointInterface> points,
    {double? anchorLng}) {
  if (points.isEmpty) return points;
  final first = points.first;
  var prevLng = anchorLng == null
      ? normalizeLng(first.longitude)
      : anchorLng + normalizeLng(first.longitude - anchorLng);
  final result = [GeoPoint.fromLatLong(first.latitude, prevLng)];
  for (int i = 1; i < points.length; i++) {
    prevLng += normalizeLng(points[i].longitude - points[i - 1].longitude);
    result.add(GeoPoint.fromLatLong(points[i].latitude, prevLng));
  }
  return result;
}

/// A continuous path for map engines that accept longitudes beyond ±180°.
List<GeoPointInterface> buildUnwrappedPolylinePath(
    List<GeoPointInterface> points,
    {required bool geodesic}) {
  if (points.length < 2) return [];
  return _unwrapContinuous(_densifyAndNormalize(points, geodesic));
}

PolygonRings buildUnwrappedPolygonRings(
    List<GeoPointInterface> points, List<List<GeoPointInterface>> holes,
    {required bool geodesic}) {
  if (points.length < 3)
    return const PolygonRings(outerRings: [], holeRings: []);
  List<GeoPointInterface> ring(List<GeoPointInterface> input,
          {double? anchorLng}) =>
      _unwrapContinuous(
          densifyPolygonRing(input, geodesic: geodesic)
              .map((p) => p.normalize())
              .toList(),
          anchorLng: anchorLng);
  final outer = ring(points);
  if (outer.isEmpty) return const PolygonRings(outerRings: [], holeRings: []);
  final inner = holes
      .where((h) => h.length >= 3)
      .map((h) => ring(h, anchorLng: outer.first.longitude))
      .where((h) => h.length >= 3)
      .toList();
  return PolygonRings(outerRings: [outer], holeRings: inner);
}

List<GeoPointInterface> _densifyAndNormalize(
    List<GeoPointInterface> points, bool geodesic) {
  final densify = geodesic
      ? WGS84Geodesic.createInterpolatePoints
      : Planar.createInterpolatePoints;
  return densify(points).map((point) => point.normalize()).toList();
}

/// Drivers restricted to ±180° use the split pipeline. MapLibre uses the
/// continuous pipeline above so its holes remain attached across the seam.
PolygonRings buildPolygonRings(
    List<GeoPointInterface> points, List<List<GeoPointInterface>> holes,
    {required bool geodesic}) {
  if (points.length < 3)
    return const PolygonRings(outerRings: [], holeRings: []);
  List<GeoPointInterface> ring(List<GeoPointInterface> input) =>
      densifyPolygonRing(input, geodesic: geodesic)
          .map((p) => p.normalize())
          .toList();
  final outer = splitRingByMeridian(ring(points), geodesic: geodesic)
      .where((r) => r.length >= 3)
      .toList();
  return PolygonRings(
      outerRings: outer,
      holeRings: outer.length == 1
          ? holes
              .where((r) => r.length >= 3)
              .map(ring)
              .where((r) => r.length >= 3)
              .toList()
          : []);
}

List<T> closeRing<T>(List<T> ring) =>
    ring.isNotEmpty && ring.first != ring.last ? [...ring, ring.first] : ring;
