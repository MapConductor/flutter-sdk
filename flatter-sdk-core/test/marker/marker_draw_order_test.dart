import 'dart:typed_data';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const p = GeoPoint.fromLatLong;
  final tokyo = p(35.7, 139.8), sydney = p(-33.9, 151.2);
  final north = p(35.71, 139.8),
      south = p(35.69, 139.8),
      east = p(35.7, 139.81),
      west = p(35.7, 139.79);
  final order = MarkerDrawOrder.of, integer = MarkerDrawOrder.ofInt;
  bool inFront(GeoPoint a, GeoPoint b, double heading,
          [double origin = 139.8]) =>
      order(null, a, headingDegrees: heading, originLongitude: origin) >
      order(null, b, headingDegrees: heading, originLongitude: origin);
  test('explicit zIndex beats unspecified in both hemispheres', () {
    final extreme = p(-89.9, -179.9);
    for (final point in [tokyo, sydney, extreme, p(89.9, 179.9)]) {
      expect(order(1, point), greaterThan(order(null, point)));
      expect(integer(1, point), greaterThan(integer(null, point)));
    }
    expect(order(1, tokyo), greaterThan(order(null, extreme)));
    expect(integer(1, tokyo), greaterThan(integer(null, extreme)));
  });
  test('zIndex is primary including negatives', () {
    expect(order(-1, sydney), lessThan(order(0, tokyo)));
    expect(order(2, tokyo), greaterThan(order(1, sydney)));
    expect(integer(-1, sydney), lessThan(integer(0, tokyo)));
  });
  test('south then west break ties', () {
    expect(order(null, tokyo), greaterThan(order(null, p(35.7001, 139.8))));
    expect(order(null, p(35.7, 139.7999)), greaterThan(order(null, tokyo)));
    expect(order(3, sydney), greaterThan(order(3, tokyo)));
    final floats = Float32List.fromList(
        [order(null, p(35.7 - .0001, 139.8)), order(null, tokyo)]);
    expect(floats.first, greaterThan(floats.last));
    expect(integer(null, sydney), greaterThan(integer(null, tokyo)));
  });
  test('tiebreak stays below half', () {
    expect(order(0, p(-90, -180)), lessThan(.5));
    expect(order(0, p(90, 180)), greaterThanOrEqualTo(0));
  });
  test('zero heading preserves north up order', () {
    final points = [
      tokyo,
      sydney,
      north,
      south,
      east,
      west,
      p(60, -170),
      p(-10, 20)
    ];
    for (final a in points) {
      for (final b in points) {
        if (a != b)
          expect(inFront(a, b, 0, 0), order(null, a) > order(null, b));
      }
    }
  });
  test('lower on screen is in front at every heading', () {
    for (final (a, b, h) in [
      (south, north, 0),
      (west, east, 0),
      (west, east, 90),
      (north, south, 90),
      (north, south, 180),
      (east, west, 270),
      (south, north, 270)
    ]) {
      expect(inFront(a, b, h.toDouble()), isTrue, reason: 'heading $h');
    }
  });
  test('zIndex dominates at every heading', () {
    final points = [north, south, east, west, sydney];
    for (final h in [0.0, 45.0, 90.0, 135.0, 180.0, 270.0, 359.0]) {
      final frame =
          MarkerDrawOrderFrame(headingDegrees: h, originLongitude: 139.8);
      for (final a in points) {
        for (final b in points) {
          expect(order(1, a, frame: frame),
              greaterThan(order(null, b, frame: frame)));
          expect(integer(1, a, frame: frame),
              greaterThan(integer(null, b, frame: frame)));
          expect(order(0, a, frame: frame), inClosedOpenRange(0, .5));
        }
      }
    }
  });
  test('antimeridian pair orders across the seam', () {
    final a = p(0, 179.99), b = p(0, -179.99);
    expect(inFront(a, b, 90, 180), isTrue);
    expect(inFront(b, a, 270, 180), isTrue);
  });
  test('frame changes only on bearing or far origin', () {
    MarkerDrawOrderFrame frame(double h, [double x = 139]) =>
        MarkerDrawOrderFrame(headingDegrees: h, originLongitude: x);
    final f = frame(10);
    expect(frame(10.2, 150).differsEnoughFrom(f), isFalse);
    expect(frame(10.6).differsEnoughFrom(f), isTrue);
    expect(frame(359.9).differsEnoughFrom(frame(.5)), isTrue);
    expect(frame(359.9).differsEnoughFrom(frame(.1)), isFalse);
    expect(frame(10, -100).differsEnoughFrom(f), isTrue);
  });
}
