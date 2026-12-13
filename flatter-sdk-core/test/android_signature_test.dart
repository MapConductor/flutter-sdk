import 'dart:typed_data';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flatter_sdk_core/src/circle/circle_tile_geometry.dart'
    as circles;
import 'package:flatter_sdk_core/src/polygon/polygon_tile_geometry.dart'
    as polygons;
import 'package:flatter_sdk_core/src/polyline/polyline_tile_geometry.dart'
    as lines;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const origin = GeoPoint.fromLatLong(0, 0);
  const points = [
    origin,
    GeoPoint.fromLatLong(1, 1),
    GeoPoint.fromLatLong(1, 0)
  ];
  test('copy keeps omitted callbacks and explicitly clears null callbacks', () {
    void callback(Object state) {}
    final marker = MarkerState(
        position: origin,
        onClick: callback,
        onDrag: callback,
        onAdded: callback,
        onAnimateEnd: callback);
    final copied = marker.copy(onClick: null, onAdded: null);
    expect(copied.onDrag, same(callback));
    expect(copied.onAnimateEnd, same(callback));
    expect(copied.onClick, isNull);
    expect(copied.onAdded, isNull);
    final bounds = GeoRectBounds(southWest: origin, northEast: points[1]);
    final circle = CircleState(
        center: origin, radiusMeters: 2, onClick: callback, onAdded: callback);
    final line =
        PolylineState(points: points, onClick: callback, onAdded: callback);
    final polygon =
        PolygonState(points: points, onClick: callback, onAdded: callback);
    final rectangle =
        RectangleState(bounds: bounds, onClick: callback, onAdded: callback);
    final ground = GroundImageState(
        bounds: bounds,
        image: Uint8List(4),
        onClick: callback,
        onAdded: callback);
    final raster = RasterLayerState(
        source: const RasterLayerSource.TileJson(url: 'https://example.com'),
        onAdded: callback);
    expect([
      circle.copy().onAdded,
      line.copy().onClick,
      polygon.copy().onAdded,
      rectangle.copy().onClick,
      ground.copy().onAdded,
      raster.copy().onAdded
    ], everyElement(same(callback)));
    expect([
      circle.copy(onClick: null).onClick,
      line.copy(onAdded: null).onAdded,
      polygon.copy(onClick: null).onClick,
      rectangle.copy(onAdded: null).onAdded,
      ground.copy(onClick: null).onClick,
      raster.copy(onAdded: null).onAdded
    ], everyElement(isNull));
  });

  test('copy handler inference exposes event and state fields', () {
    String? id;
    final state = MarkerState(position: origin, id: 'pin')
        .copy(id: 'pin', onClick: (marker) => id = marker.id);
    state.onClick!(state);
    expect(id, 'pin');
    final circle = CircleState(center: origin, radiusMeters: 3)
        .copy(id: 'circle', onClick: (event) => id = event.state.id);
    circle.onClick!(CircleEvent(state: circle, clicked: origin));
    expect(id, 'circle');
  });

  test('record returns visibility for all three painter implementations', () {
    for (final visible in [false, true]) {
      final color = visible ? 0xff123456 : 0;
      final scene = GlShapeScene(32);
      final circle = circles.TileCircle.from(CircleState(
          center: origin, radiusMeters: 5, fillColor: Color(color), strokeColor: Color(0)))!;
      final polygon = polygons.TilePolygon.from(
          PolygonState(points: points, fillColor: Color(color), strokeColor: Color(0)))!;
      final line = lines.TilePolyline.from(
          PolylineState(points: points, strokeColor: Color(color)))!;
      expect(
          circles.CircleTilePainter().record(
              scene, circle, const circles.CircleTileDot(1, 1), 0, 0, 1),
          visible);
      expect(
          PolygonTilePainter().record(
              scene, polygon, const polygons.PolygonTileDot(1, 1), 0, 0, 1),
          visible);
      expect(
          lines.PolylineTilePainter()
              .record(scene, line, const lines.PolylineTileDot(1, 1), 0, 0, 1),
          visible);
      expect(scene.commands.length, visible ? 3 : 0);
    }
  });

  test('ordered updates accept duplicate indices and apply the last value', () {
    final renderer = PolygonTileRenderer();
    addTearDown(renderer.clear);
    final polygon = polygons.TilePolygon.from(PolygonState(points: points))!;
    renderer.setItems([polygon]);
    final void Function(List<(int, polygons.TilePolygon?)>) update =
        renderer.update;
    update([(0, null), (0, polygon)]);
    expect(renderer.itemAt(0), same(polygon));
    update([(0, polygon), (0, null)]);
    expect(renderer.itemAt(0), isNull);
  });
}
