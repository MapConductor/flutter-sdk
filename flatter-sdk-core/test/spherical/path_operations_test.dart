import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const from = GeoPoint(latitude: 0, longitude: 179, altitude: 10);
  const to = GeoPoint(latitude: 0, longitude: -179, altitude: 30);

  test('both path models keep endpoints and densify across the antimeridian',
      () {
    for (final densify in [
      Planar.createInterpolatePoints,
      WGS84Geodesic.createInterpolatePoints,
    ]) {
      final points = densify([from, to], maxSegmentLength: 100000);
      expect(points, hasLength(3));
      expect(points.first, same(from));
      expect(points.last, same(to));
      expect(points[1].longitude.abs(), closeTo(180, 1e-8));
      expect(points[1].altitude, closeTo(20, 1e-8));
    }
  });

  test('planar hit uses the short segment across the antimeridian', () {
    final hit = Planar.pointOnLineOrNull(
      from: from,
      to: to,
      position: const GeoPoint.fromLatLong(0.01, 180),
      thresholdMeters: 1200,
    )!;
    expect(hit.$1.longitude.abs(), closeTo(180, 1e-8));
    expect(hit.$1.altitude, closeTo(20, 1e-8));
    expect(hit.$2, closeTo(1111.32954, 1e-5));
  });
}
