import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const tokyo = GeoPoint.fromLatLong(35.68, 139.76);
  List<GeoPointInterface> hawaii() => circleToRing(
      center: const GeoPoint.fromLatLong(21.3, -157.85),
      radiusMeters: 2800000,
      geodesic: true);
  test('geodesic points are equidistant from center', () {
    final ring =
        circleToRing(center: tokyo, radiusMeters: 50000, geodesic: true);
    expect(ring, hasLength(DEFAULT_CIRCLE_SEGMENTS));
    for (final p in ring) {
      expect(Spherical.computeDistanceBetween(tokyo, p), closeTo(50000, 1));
    }
  });
  test('planar approximation at mid latitude stays within one percent', () {
    final ring =
        circleToRing(center: tokyo, radiusMeters: 10000, geodesic: false);
    expect(ring, hasLength(DEFAULT_CIRCLE_SEGMENTS));
    for (final p in ring) {
      expect(WGS84Geodesic.computeDistanceBetween(tokyo, p),
          inInclusiveRange(9900, 10100));
    }
  });
  test('antimeridian ring is unwrapped and continuous', () {
    final ring = hawaii();
    expect(ring, isNotEmpty);
    for (int i = 1; i < ring.length; i++) {
      expect((ring[i].longitude - ring[i - 1].longitude).abs(), lessThan(180));
    }
    expect(
        ring.map((p) => p.latitude), everyElement(inInclusiveRange(-90, 90)));
  });
  test('normalized fragments stay in the longitude range', () {
    final fragments = splitRingByMeridian(
        [for (final p in hawaii()) GeoPoint.from(p).normalize()],
        geodesic: true);
    expect(fragments, isNotEmpty);
    for (final ring in fragments) {
      expect(ring.map((p) => p.longitude),
          everyElement(inInclusiveRange(-180, 180)));
    }
  });
  test('degenerate inputs produce no points', () {
    expect(
        circleToRing(center: tokyo, radiusMeters: 0, geodesic: true), isEmpty);
    expect(circleToRing(center: tokyo, radiusMeters: -1, geodesic: false),
        isEmpty);
    expect(
        circleToRing(
            center: tokyo, radiusMeters: 100, geodesic: true, segments: 2),
        isEmpty);
  });
  test('planar ring stays finite near pole', () {
    final ring = circleToRing(
        center: const GeoPoint.fromLatLong(89.9999, 0),
        radiusMeters: 1000,
        geodesic: false);
    for (final p in ring) {
      expect(p.latitude.isFinite && p.longitude.isFinite, isTrue);
      expect(p.latitude, inInclusiveRange(-90, 90));
    }
  });
}
