import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (label, from, to, latitude, longitude) in [
    (
      'eastward',
      const GeoPoint.fromLatLong(10, 170),
      const GeoPoint.fromLatLong(20, -170),
      15.0,
      180.0
    ),
    (
      'westward',
      const GeoPoint.fromLatLong(10, -170),
      const GeoPoint.fromLatLong(20, 170),
      15.0,
      -180.0
    ),
    (
      'asymmetric',
      const GeoPoint.fromLatLong(0, 175),
      const GeoPoint.fromLatLong(40, -165),
      10.0,
      180.0
    ),
  ]) {
    test('$label crossing interpolates latitude on the shorter arc', () {
      final result = interpolateAtMeridianLinear(from, to);
      expect(result.longitude, closeTo(longitude, 1e-9));
      expect(result.latitude, closeTo(latitude, 1e-9));
    });
  }

  test('splitByMeridian inserts matching points on both sides', () {
    final segments = splitByMeridian(
      [
        const GeoPoint.fromLatLong(10, 170),
        const GeoPoint.fromLatLong(20, -170)
      ],
      geodesic: false,
    );
    expect(segments, hasLength(2));
    expect(segments.first.last.longitude, closeTo(180, 1e-9));
    expect(segments.first.last.latitude, closeTo(15, 1e-9));
    expect(segments.last.first.longitude, closeTo(-180, 1e-9));
    expect(segments.last.first.latitude, closeTo(15, 1e-9));
  });
}
