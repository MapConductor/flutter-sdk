import 'dart:typed_data';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flatter_sdk_core/src/polygon/polygon_tile_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

List<GeoPoint> square(double lat, double lon, double size) => [
      GeoPoint.fromLatLong(lat, lon),
      GeoPoint.fromLatLong(lat, lon + size),
      GeoPoint.fromLatLong(lat + size, lon + size),
      GeoPoint.fromLatLong(lat + size, lon),
    ];

void main() {
  test(
      'grid returns intersecting polygons once in draw order and skips removed slots',
      () {
    final polygons = [
      for (final ring in [
        square(0, 0, .01),
        square(0, 1, .01),
        square(0, .005, .2),
        square(-60, -100, 120)
      ])
        TilePolygon.from(PolygonState(points: ring))
    ];
    final index = PolygonGridIndex.build(polygons);
    final b0 = polygons[0]!.bbox, b1 = polygons[1]!.bbox;
    Int32List query(Float64List b) =>
        index.query(polygons, b[0], b[1], b[2], b[3]);
    expect(query(b0), [0, 2, 3]);
    expect(query(b1), [1, 3]);
    polygons[0] = null;
    expect(query(b0), [2, 3]);
  });

  test('integer stack grows without reordering and deduplicates a copy', () {
    final values = IntList(0)
      ..add(4)
      ..add(1)
      ..add(4)
      ..add(2);
    expect(values.toSortedDistinctArray(), [1, 2, 4]);
    expect(values.pop(), 2);
    expect(values.toArray(), [4, 1, 4]);
  });
  test('outer and hole rings have opposite winding and normalized bounds', () {
    final outer = square(0, 0, 10);
    final inner = square(1, 1, 1);
    for (final reverse in [false, true]) {
      final tile = TilePolygon.from(PolygonState(
        points: reverse ? outer.reversed.toList() : outer,
        holes: [reverse ? inner.reversed.toList() : inner],
      ))!;
      expect(signedArea(tile.rings[0]), greaterThan(0));
      expect(signedArea(tile.rings[1]), lessThan(0));
      expect(tile.bbox[0], 0.5);
      expect(tile.bbox[1], lessThan(tile.bbox[3]));
      expect(tile.bbox[3], 0.5);
    }
  });

  test('incomplete rings are skipped and vertex count includes holes', () {
    final outer = square(0, 0, 10);
    final state = PolygonState(
        points: outer, holes: [outer.take(2).toList(), square(1, 1, 1)]);
    expect(TilePolygon.from(state)!.rings, hasLength(2));
    expect(
        TilePolygon.from(state.copy(points: outer.take(2).toList())), isNull);
    expect(PolygonTileSet.vertexCount([state]), 10);
  });

  test('simplification preserves deviations exceeding half a pixel', () {
    final points = Float64List.fromList([0, 0, 2, 0.4, 4, 0, 6, 1, 8, 0]);
    expect(douglasPeucker(points, 5, 0.5), [0, 0, 4, 0, 6, 1, 8, 0]);
  });

  test('subpixel polygons are dots and outlines begin at four pixels', () {
    final state = PolygonState(points: square(0, 0, 1));
    final tile = TilePolygon.from(state)!;
    expect(simplifyPolygon(tile, 128), isA<PolygonTileDot>());
    expect((simplifyPolygon(tile, 1024) as PolygonTileRings).outlined, isFalse);
    expect((simplifyPolygon(tile, 2048) as PolygonTileRings).outlined, isTrue);
  });

  test('geodesic shapes and shapes spanning half the world cannot tile', () {
    final state = PolygonState(points: square(0, 0, 1));
    expect(PolygonTileSet.canTile(state), isTrue);
    expect(PolygonTileSet.canTile(state.copy(geodesic: true)), isFalse);
    expect(
        PolygonTileSet.canTile(state.copy(points: const [
          GeoPoint.fromLatLong(0, -100),
          GeoPoint.fromLatLong(0, 80),
          GeoPoint.fromLatLong(1, 80),
        ])),
        isFalse);
  });
}
