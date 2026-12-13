import 'dart:typed_data';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flatter_sdk_core/src/polyline/polyline_tile_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

const origin = GeoPoint.fromLatLong(0, 0);

void main() {
  test('either threshold enables tiling', () {
    expect(PolylineTilingOptions.Default.shouldUseTiles(1999, 49999), isFalse);
    expect(PolylineTilingOptions.Default.shouldUseTiles(2000, 0), isTrue);
    expect(PolylineTilingOptions.Default.shouldUseTiles(10, 50000), isTrue);
    expect(PolylineTilingOptions.Disabled.shouldUseTiles(100000, 10000000),
        isFalse);
  });

  test('geodesic, wide, and too-short paths use the native route', () {
    final state =
        PolylineState(points: [origin, const GeoPoint.fromLatLong(1, 1)]);
    expect(PolylineTileSet.canTile(state), isTrue);
    expect(PolylineTileSet.canTile(state.copy(geodesic: true)), isFalse);
    expect(PolylineTileSet.canTile(state.copy(points: [origin])), isFalse);
    expect(
        PolylineTileSet.canTile(state.copy(points: const [
          GeoPoint.fromLatLong(0, -100),
          GeoPoint.fromLatLong(0, 80)
        ])),
        isFalse);
    expect(
        PolylineTileSet.vertexCount([
          state,
          state.copy(points: [origin, origin, origin])
        ]),
        5);
  });

  test('paths remain open and have normalized bounding boxes', () {
    final line = TilePolyline.from(PolylineState(points: [
      origin,
      const GeoPoint.fromLatLong(0, 90),
      origin,
    ]))!;
    expect(line.path, hasLength(6));
    expect(line.bbox, [0.5, 0.5, 0.75, 0.5]);
    expect(TilePolyline.from(PolylineState(points: [origin])), isNull);
  });

  test('pixel snapping removes duplicates and straight points but keeps ends',
      () {
    final line = TilePolyline(
      path: Float64List.fromList(
          [0.5, 0.5, 0.5004, 0.5001, 0.505, 0.5, 0.51, 0.5, 0.51, 0.51]),
      bbox: Float64List.fromList([0.5, 0.5, 0.51, 0.51]),
      color: 0xff000000,
      strokeWidth: 2,
    );
    expect((simplifyPolyline(line, 1000) as PolylineTilePath).points,
        [500, 500, 510, 500, 510, 510]);
    final straight = TilePolyline.from(PolylineState(
      points: List.generate(20, (i) => GeoPoint.fromLatLong(0, i * 0.5)),
    ))!;
    expect((simplifyPolyline(straight, 16384) as PolylineTilePath).points,
        hasLength(4));
  });

  test('subpixel paths become dots while a longer round trip keeps its path',
      () {
    final tiny = TilePolyline.from(
        PolylineState(points: [origin, const GeoPoint.fromLatLong(0, 0.001)]))!;
    final dot = simplifyPolyline(tiny, 256) as PolylineTileDot;
    expect(dot.x, closeTo(128, 0.01));
    expect(dot.y, closeTo(128, 0.01));
    final roundTrip = TilePolyline(
      path: Float64List.fromList([0.5, 0.5, 0.5012, 0.5, 0.5001, 0.5]),
      bbox: Float64List.fromList([0.5, 0.5, 0.5012, 0.5]),
      color: 0xff000000,
      strokeWidth: 2,
    );
    expect(simplifyPolyline(roundTrip, 1000), isA<PolylineTilePath>());
    expect(simplifyPolyline(roundTrip, 800), isA<PolylineTileDot>());
  });

  test('transparent and zero-width strokes contribute no padding', () {
    final line = PolylineState(
        points: [origin, const GeoPoint.fromLatLong(1, 1)], strokeWidth: 6);
    final painter = PolylineTilePainter();
    expect(
        painter.strokeWidth(TilePolyline.from(line.copy(strokeColor: Color(0)))!), 0);
    expect(
        painter.strokeWidth(TilePolyline.from(line.copy(strokeWidth: 0))!), 0);
    expect(painter.strokeWidth(TilePolyline.from(line)!), 6);
  });
}
