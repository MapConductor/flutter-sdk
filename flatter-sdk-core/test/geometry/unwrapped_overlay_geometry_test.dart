import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('unwrappedPolyline_antimeridianCrossing_isSingleContinuousPath', () {
    const points = [
      GeoPoint.fromLatLong(35.68, 139.76),
      GeoPoint.fromLatLong(40.71, -74)
    ];
    final path = buildUnwrappedPolylinePath(points, geodesic: true);
    for (int i = 1; i < path.length; i++)
      expect((path[i].longitude - path[i - 1].longitude).abs(), lessThan(180));
    final split = buildPolylineSegments(points, geodesic: true);
    expect(path.length, split.expand((s) => s).length - 2 * (split.length - 1));
  });
  test('unwrappedPolygon_antimeridianCrossing_keepsSingleOuterAndHoles', () {
    const outer = [
      GeoPoint.fromLatLong(10, 170),
      GeoPoint.fromLatLong(10, -170),
      GeoPoint.fromLatLong(20, -170),
      GeoPoint.fromLatLong(20, 170)
    ];
    const hole = [
      GeoPoint.fromLatLong(14, -178),
      GeoPoint.fromLatLong(14, -176),
      GeoPoint.fromLatLong(16, -176),
      GeoPoint.fromLatLong(16, -178)
    ];
    final rings = buildUnwrappedPolygonRings(outer, [hole], geodesic: false);
    expect(rings.outerRings.single.map((p) => p.longitude),
        everyElement(inInclusiveRange(169.99, 190.01)));
    expect(rings.holeRings.single.first.longitude, closeTo(182, 1e-8));
  });
}
