import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flatter_for_maplibre/src/maplibre_map_view_holder.dart';
import 'package:flatter_for_maplibre/src/maplibre_shape_overlay_renderer.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:flutter_test/flutter_test.dart';

class _Map extends Fake implements ml.MapLibreMapController {
  final sources = <String, List>{};
  @override
  dynamic noSuchMethod(Invocation call) {
    final args = call.positionalArguments;
    switch (call.memberName) {
      case #setGeoJsonSource:
        sources[args.first as String] = (args[1] as Map)['features'] as List;
        return Future<void>.value();
    }
    return super.noSuchMethod(call);
  }
}

MapLibreMapViewHolder _holder(_Map map) =>
    MapLibreMapViewHolder(map)..styleLoaded = true;

MapLibrePolygonCompositeRenderer _composite(_Map map) {
  final holder = _holder(map);
  return MapLibrePolygonCompositeRenderer(
    fill: MapLibrePolygonOverlayRenderer(
      layer: MapLibrePolygonLayer(
        sourceId: 'polygon-fill-source',
        layerId: 'polygon-fill-layer',
      ),
      polygonManager: PolygonManager<MapLibreActualPolygon>(),
      holder: holder,
    ),
    outline: MapLibrePolylineOverlayRenderer(
      layer: MapLibrePolylineLayer(
        sourceId: 'polygon-outline-source',
        layerId: 'polygon-outline-layer',
      ),
      polylineManager: PolylineManager<MapLibreActualPolyline>(),
      holder: holder,
    ),
  );
}

void main() {
  final outer = [
    for (final (y, x) in [(0.0, 0.0), (0.0, 5.0), (5.0, 5.0), (5.0, 0.0)])
      GeoPoint.fromLatLong(y, x),
  ];
  test(
    'fill merges holes and outline follows only the closed outer ring',
    () async {
      final map = _Map(), renderer = _composite(map);
      final controller = MapLibrePolygonController(renderer: renderer);
      List<GeoPoint> hole(double n) => [
        for (final p in outer)
          GeoPoint.fromLatLong(n + p.latitude * .4, n + p.longitude * .4),
      ];
      final state = PolygonState(
        id: 'p',
        points: outer,
        holes: [hole(1), hole(2)],
        strokeWidth: 4,
      );
      await controller.add([state]);
      expect(
        map.sources['polygon-fill-source']!.single['geometry']['coordinates'],
        hasLength(2),
      );
      expect(state.holes, hasLength(2));
      final line = map.sources['polygon-outline-source']!.single;
      expect(line['id'], 'polyline-outline-p-0');
      expect(line['properties']['strokeWidth'], 4);
      final path = line['geometry']['coordinates'] as List;
      expect(path.length, greaterThanOrEqualTo(5));
      expect(
        MapLibrePolygonCompositeRenderer.toOutlineState(state)!.points,
        hasLength(5),
      );
      expect(path.first, path.last);
      await controller.clear();
      expect(map.sources.values, everyElement(isEmpty));
    },
  );
  test('circle derives ordering from center unless explicitly set', () async {
    final map = _Map();
    final renderer = MapLibreCircleOverlayRenderer(
      layer: MapLibreCircleLayer(
        sourceId: 'circle-source',
        layerId: 'circle-layer',
      ),
      circleManager: CircleManager<MapLibreActualCircle>(),
      holder: _holder(map),
    );
    final circle = CircleState(
      center: const GeoPoint.fromLatLong(35, 139),
      radiusMeters: 10,
    );
    int z() =>
        (renderer.createCircle(circle)!['properties'] as Map)['zIndex'] as int;
    expect(z(), -35000139);
    circle.zIndex = 0;
    expect(z(), 0);
    expect(renderer.layer.strokeLayerId, 'circle-layer-stroke');
  });
  test('line uses integer extra only when zIndex is zero', () {
    final renderer = _composite(_Map()).outline;
    int z(PolylineState line) =>
        (renderer.createPolyline(line)!.single['properties']! as Map)['zIndex'] as int;
    final line = PolylineState(points: outer, extra: 15);
    expect(z(line), 15);
    line.zIndex = -3;
    expect(z(line), -3);
    line.zIndex = 0;
    line.extra = '15';
    expect(z(line), 0);
  });

  test('destroy releases both polygon feature collections', () async {
    final map = _Map(), renderer = _composite(map);
    final controller = MapLibrePolygonController(renderer: renderer);
    await controller.add([PolygonState(points: outer)]);
    expect(map.sources.values, everyElement(isNotEmpty));
    controller.destroy();
    await renderer.onPostProcess();
    expect(map.sources.values, everyElement(isEmpty));
  });
  test(
    'antimeridian outline is one path in the same world copy as the hole',
    () {
      final renderer = _composite(_Map());
      const points = [
        GeoPoint.fromLatLong(10, 179),
        GeoPoint.fromLatLong(10, -179),
        GeoPoint.fromLatLong(11, -179),
        GeoPoint.fromLatLong(11, 179),
      ];
      const hole = [
        GeoPoint.fromLatLong(10.2, -179.8),
        GeoPoint.fromLatLong(10.3, -179.4),
        GeoPoint.fromLatLong(10.6, -179.7),
      ];
      final state = PolygonState(points: points, holes: [hole]);
      final fill =
          renderer.fill.createPolygon(state)!.single['geometry'] as Map;
      final line =
          renderer.outline
                  .createPolyline(
                    MapLibrePolygonCompositeRenderer.toOutlineState(state)!,
                  )!
                  .single['geometry']
              as Map;
      expect(line['type'], 'LineString');
      expect(fill['coordinates'][1].first.first, closeTo(180.2, 1e-8));
      expect(
        line['coordinates'].map((p) => p.first),
        everyElement(inInclusiveRange(178.99, 181.01)),
      );
    },
  );
}
