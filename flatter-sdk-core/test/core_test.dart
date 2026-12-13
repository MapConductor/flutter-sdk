import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WGS84 geodesic follows the equator across the antimeridian', () {
    const from = GeoPoint(latitude: 0, longitude: 179, altitude: 10);
    const to = GeoPoint(latitude: 0, longitude: -179, altitude: 30);
    expect(WGS84Geodesic.computeDistanceBetween(from, to),
        closeTo(222638.9816, 0.0001));
    final midpoint =
        WGS84Geodesic.interpolate(from: from, to: to, fraction: 0.5);
    expect(midpoint.latitude, closeTo(0, 1e-8));
    expect(midpoint.longitude.abs(), closeTo(180, 1e-8));
    expect(midpoint.altitude, 20);
  });

  test('Coordinate comparison, hash and formatting follow Kotlin', () {
    const origin = GeoPoint(latitude: 0, longitude: 0);
    expect(origin, const GeoPoint(latitude: 0.00000005, longitude: 0));
    expect(const GeoPoint(latitude: -1, longitude: 2, altitude: 3).hashCode,
        1670064447);
    expect(const GeoPoint(latitude: 1.2, longitude: -1.2).toUrlValue(1),
        '1.1,-1.1');
  });

  test('Mutex releases after an asynchronous failure', () async {
    final mutex = Mutex();
    final order = <int>[];
    final first = mutex.withLock(() async {
      order.add(1);
      await Future<void>.value();
      order.add(2);
      throw StateError('failed');
    });
    final second = mutex.withLock(() => order.add(3));
    await expectLater(first, throwsStateError);
    await second;
    expect(order, [1, 2, 3]);
  });
}
