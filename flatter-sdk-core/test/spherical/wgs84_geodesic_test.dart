import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const tokyo = GeoPoint.fromLatLong(35.6762, 139.6503);
  const newYork = GeoPoint.fromLatLong(40.7128, -74.0060);
  const london = GeoPoint.fromLatLong(51.5074, -0.1278);
  final distance = WGS84Geodesic.computeDistanceBetween;

  test('distance matches known geodesic values', () {
    expect(distance(tokyo, newYork), closeTo(10860000, 20000));
    expect(distance(tokyo, london), closeTo(9582000, 20000));
    expect(
        distance(
            const GeoPoint.fromLatLong(0, 0), const GeoPoint.fromLatLong(0, 1)),
        closeTo(111320, 100));
  });

  test('distance is symmetric and coincident points have zero distance', () {
    expect(distance(tokyo, newYork), closeTo(distance(newYork, tokyo), 0.01));
    expect(distance(tokyo, tokyo), closeTo(0, 0.001));
  });

  test('distance agrees with spherical within ellipsoid tolerance', () {
    final spherical = Spherical.computeDistanceBetween(tokyo, newYork);
    expect((distance(tokyo, newYork) - spherical).abs() / spherical,
        lessThan(0.005));
  });

  test('interpolation preserves endpoints and equal midpoint distances', () {
    final start =
        WGS84Geodesic.interpolate(from: tokyo, to: newYork, fraction: 0);
    final end =
        WGS84Geodesic.interpolate(from: tokyo, to: newYork, fraction: 1);
    expect(start.latitude, closeTo(tokyo.latitude, 1e-6));
    expect(start.longitude, closeTo(tokyo.longitude, 1e-6));
    expect(end.latitude, closeTo(newYork.latitude, 1e-6));
    expect(end.longitude, closeTo(newYork.longitude, 1e-6));
    final mid =
        WGS84Geodesic.interpolate(from: tokyo, to: newYork, fraction: 0.5);
    expect(distance(tokyo, mid), closeTo(distance(mid, newYork), 1));
    expect(distance(tokyo, newYork),
        closeTo(distance(tokyo, mid) + distance(mid, newYork), 10));
  });

  test('nearly antipodal distance and interpolation are finite', () {
    const a = GeoPoint.fromLatLong(0, 0);
    const b = GeoPoint.fromLatLong(0.5, 179.7);
    expect(distance(a, b), allOf(greaterThan(19000000), lessThan(20100000)));
    final mid = WGS84Geodesic.interpolate(from: a, to: b, fraction: 0.5);
    expect(mid.latitude.isFinite && mid.longitude.isFinite, isTrue);
  });

  test('closest point is returned only within the hit threshold', () {
    const from = GeoPoint.fromLatLong(35, 139);
    const to = GeoPoint.fromLatLong(35, 141);
    const position = GeoPoint.fromLatLong(35.1, 140);
    final (closest, meters) = WGS84Geodesic.pointOnLineOrNull(
      from: from,
      to: to,
      position: position,
      thresholdMeters: 50000,
    )!;
    expect(closest.longitude, closeTo(140, 0.05));
    expect(meters, inInclusiveRange(1000, 20000));
    expect(
        WGS84Geodesic.pointOnLineOrNull(
          from: from,
          to: to,
          position: position,
          thresholdMeters: 1000,
        ),
        isNull);
  });

  test('initial bearing matches the geodesic reference', () {
    expect(WGS84Geodesic.computeHeading(tokyo, newYork), closeTo(25, 3));
  });

  test('offset matches the requested distance and heading', () {
    final destination = WGS84Geodesic.computeOffset(
        origin: tokyo, distance: 100000, heading: 90);
    expect(distance(tokyo, destination), closeTo(100000, 1));
    expect(WGS84Geodesic.computeHeading(tokyo, destination), closeTo(90, 1e-3));
  });

  test('offset origin approximately inverts offset', () {
    final destination = WGS84Geodesic.computeOffset(
        origin: tokyo, distance: 10000, heading: 90);
    final origin = WGS84Geodesic.computeOffsetOrigin(
        to: destination, distance: 10000, heading: 90);
    expect(origin, isNotNull);
    expect(distance(tokyo, origin!), lessThan(100));
  });

  test('length sums the segments', () {
    expect(WGS84Geodesic.computeLength([tokyo, newYork, london]),
        closeTo(distance(tokyo, newYork) + distance(newYork, london), 1));
  });

  test('ellipsoidal cell area matches the reference', () {
    const cell = [
      GeoPoint.fromLatLong(0, 0),
      GeoPoint.fromLatLong(1, 0),
      GeoPoint.fromLatLong(1, 1),
      GeoPoint.fromLatLong(0, 1),
    ];
    final area = WGS84Geodesic.computeArea(cell);
    final signed = WGS84Geodesic.computeSignedArea(cell);
    expect(area, closeTo(1.230846e10, 1e7));
    expect(WGS84Geodesic.computeSignedArea(cell.reversed.toList()),
        closeTo(-signed, 1));
    expect(area, closeTo(signed.abs(), 1e-3));
    expect(area, lessThan(Spherical.computeArea(cell)));
    expect(WGS84Geodesic.computeArea([tokyo, newYork]), 0);
  });
}
