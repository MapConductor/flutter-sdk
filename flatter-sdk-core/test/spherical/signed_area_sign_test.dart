import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const sw = GeoPoint.fromLatLong(35, 139);
  const se = GeoPoint.fromLatLong(35, 140);
  const ne = GeoPoint.fromLatLong(36, 140);
  const nw = GeoPoint.fromLatLong(36, 139);
  for (final (name, signedArea) in [
    ('Spherical', Spherical.computeSignedArea),
    ('WGS84Geodesic', WGS84Geodesic.computeSignedArea),
  ]) {
    test('$name clockwise rings have positive area', () {
      final clockwise = signedArea([sw, nw, ne, se]);
      final counterClockwise = signedArea([sw, se, ne, nw]);
      expect(clockwise, greaterThan(0));
      expect(counterClockwise, lessThan(0));
      expect(clockwise, closeTo(-counterClockwise, 1e-3));
    });
  }
}
