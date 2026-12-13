import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Bounds traverse the antimeridian', () {
    final bounds = GeoRectBounds()
      ..extend(const GeoPoint.fromLatLong(10, 179))
      ..extend(const GeoPoint.fromLatLong(12, -179));
    expect(bounds.toSpan()!.longitude, 2);
    expect(bounds.center!.longitude, 180);
    expect(bounds.contains(const GeoPoint.fromLatLong(11, 0)), isFalse);
    expect(bounds.contains(const GeoPoint.fromLatLong(11, 180)), isTrue);
  });

  test('Empty bounds adopt the other bounds in place', () {
    final empty = GeoRectBounds();
    final other = GeoRectBounds(
      southWest: const GeoPoint(latitude: 10, longitude: 179),
      northEast: const GeoPoint(latitude: 11, longitude: -179),
    );
    expect(empty.union(other), same(empty));
    expect(empty.equals(other), isTrue);
    expect(other.union(GeoRectBounds()), same(other));
  });
}
