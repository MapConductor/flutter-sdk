import 'dart:math' as math;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flatter_sdk_core/src/circle/circle_tile_geometry.dart';
import 'package:flatter_sdk_core/src/polygon/polygon_tile_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

const boston = GeoPoint.fromLatLong(42.3555, -71.0605);
CircleState circle(double radius,
        {GeoPoint center = boston, bool geodesic = true}) =>
    CircleState(center: center, radiusMeters: radius, geodesic: geodesic);

double scale(int z) => 256.0 * (1 << z);

void main() {
  test('default tiling threshold and disabled option follow Android', () {
    expect(CircleTilingOptions.Default.shouldUseTiles(2000), isFalse);
    expect(CircleTilingOptions.Default.shouldUseTiles(2001), isTrue);
    expect(CircleTilingOptions.Disabled.shouldUseTiles(1000000), isFalse);
  });

  test('only finite positive radii can tile', () {
    expect(CircleTileSet.canTile(circle(0.1)), isTrue);
    for (final radius in [0.0, -1.0, double.nan, double.infinity]) {
      expect(CircleTileSet.canTile(circle(radius)), isFalse);
    }
  });

  test(
      'circles reaching Mercator edges, the antimeridian, or poles use the native route',
      () {
    expect(
        CircleTileSet.canTile(
            circle(10000, center: const GeoPoint.fromLatLong(85, 0))),
        isFalse);
    expect(
        CircleTileSet.canTile(
            circle(10000, center: const GeoPoint.fromLatLong(-85, 0))),
        isFalse);
    expect(
        CircleTileSet.canTile(
            circle(200000, center: const GeoPoint.fromLatLong(70, 20))),
        isTrue);
    for (final geodesic in [true, false]) {
      for (final longitude in [179.99, -179.99]) {
        expect(
            CircleTileSet.canTile(circle(2000,
                center: GeoPoint.fromLatLong(0, longitude),
                geodesic: geodesic)),
            isFalse);
      }
    }
    expect(
        CircleTileSet.canTile(
            circle(2000, center: const GeoPoint.fromLatLong(0, 179.9))),
        isTrue);
    expect(
        CircleTileSet.canTile(
            circle(2000, center: const GeoPoint.fromLatLong(0, 190))),
        isTrue);
    expect(
        TileCircle.from(
            circle(3400000, center: const GeoPoint.fromLatLong(60, 0))),
        isNull);
  });

  test('normalized bounds match a dense geodesic or planar ring', () {
    for (final geodesic in [true, false]) {
      for (final (lat, radius) in [
        (42.3555, 15.0),
        (42.3555, 5000.0),
        (70.0, 200000.0),
        (-33.0, 50000.0)
      ]) {
        final state = circle(radius,
            center: GeoPoint.fromLatLong(lat, 10), geodesic: geodesic);
        final tile = TileCircle.from(state)!;
        final ring = circleToRing(
            center: state.center,
            radiusMeters: radius,
            geodesic: geodesic,
            segments: 1024);
        final expected = mercatorBounds(toMercatorRing(ring));
        final tolerance = (expected[2] - expected[0]) * 1e-3;
        for (var i = 0; i < 4; i++) {
          expect(tile.bbox[i], closeTo(expected[i], tolerance),
              reason: 'lat=$lat radius=$radius geodesic=$geodesic');
        }
      }
    }
  });

  test('a subpixel circle uses the pixel containing its center', () {
    final tile = TileCircle.from(circle(5))!;
    final dot = simplifyCircle(tile, scale(10)) as CircleTileDot;
    expect(dot.x, (tile.x * scale(10)).floor());
    expect(dot.y, (tile.y * scale(10)).floor());
  });

  test('street-tree circles remain arcs whose sizes double at each zoom', () {
    final tile = TileCircle.from(circle(15))!;
    var previous = 0.0;
    for (var z = 16; z <= 22; z++) {
      final shape = simplifyCircle(tile, scale(z)) as CircleTileArc;
      if (previous != 0) expect(shape.radius, closeTo(previous * 2, 1e-9));
      previous = shape.radius;
    }
    expect(previous, inInclusiveRange(400, 800));
  });

  test('outlines begin at four screen pixels', () {
    final tile = TileCircle.from(circle(5))!;
    expect(
        (simplifyCircle(tile, scale(15)) as CircleTileArc).outlined, isFalse);
    expect((simplifyCircle(tile, scale(16)) as CircleTileArc).outlined, isTrue);
  });

  test('Mercator distortion selects the snapped 128-vertex ring', () {
    final tile = TileCircle.from(
        circle(200000, center: const GeoPoint.fromLatLong(70, 20)))!;
    final world = scale(6);
    final ring = simplifyCircle(tile, world) as CircleTileRing;
    expect(ring.outlined, isTrue);
    final native = tile.mercatorRing;
    for (var i = 0; i < ring.points.length; i += 2) {
      var nearest = double.infinity;
      for (var j = 0; j < native.length; j += 2) {
        nearest = math.min(
            nearest,
            math.max((native[j] * world - ring.points[i]).abs(),
                (native[j + 1] * world - ring.points[i + 1]).abs()));
      }
      expect(nearest, lessThanOrEqualTo(0.5));
    }
    final medium = TileCircle.from(circle(5000))!;
    expect(simplifyCircle(medium, scale(8)), isA<CircleTileArc>());
    expect(simplifyCircle(medium, scale(16)), isA<CircleTileRing>());
  });
}
