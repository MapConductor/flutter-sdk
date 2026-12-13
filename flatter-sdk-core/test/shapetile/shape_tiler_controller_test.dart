@TestOn('vm')
library;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

class _Holder extends MapViewHolderInterface<Object, Object> {
  @override
  final map = Object();
  @override
  final mapView = Object();
  @override
  Offset? toScreenOffset(GeoPointInterface position) => null;
}

class _Map extends BaseMapViewController {
  @override
  final holder = _Holder();
  @override
  void moveCamera(MapCameraPosition position) {}
  @override
  void animateCamera(MapCameraPosition position, int duration) {}
  @override
  void fitBounds(GeoRectBounds bounds, int padding) {}
}

class _Circles extends CircleOverlayRendererInterface<String> {
  final added = <String>[];
  final removed = <String>[];
  Set<String> refuse = {};

  @override
  List<String?> onAdd(List<CircleOverlayRendererInterfaceAddParamsInterface> data) => [
        for (final item in data)
          if (refuse.contains(item.state.id)) null else _add(item.state.id),
      ];
  String _add(String id) {
    added.add(id);
    return id;
  }

  @override
  List<String?> onChange(List<CircleOverlayRendererInterfaceChangeParamsInterface<String>> data) =>
      [for (final item in data) item.current.circle];
  @override
  void onRemove(List<CircleEntityInterface<String>> data) =>
      removed.addAll(data.map((entity) => entity.circle!));
  @override
  void onPostProcess() {}
}

class _Rasters extends RasterLayerOverlayRendererInterface<String> {
  @override
  List<String?> onAdd(List<RasterLayerOverlayRendererInterfaceAddParamsInterface> data) =>
      [for (final item in data) item.state.id];
  @override
  List<String?> onChange(List<RasterLayerOverlayRendererInterfaceChangeParamsInterface<String>> data) =>
      [for (final item in data) item.current.layer];
  @override
  void onRemove(List<RasterLayerEntityInterface<String>> data) {}
  @override
  void onPostProcess() {}
}

void main() {
  late LocalTileServer server;
  late CircleTiler tiler;
  late CircleController<String> circles;
  late CircleManager<String> manager;
  late _Circles renderer;
  late RasterLayerController<String> rasters;
  late _Map map;
  late OverlayCollector<CircleState> collector;

  setUp(() async {
    server = await LocalTileServer.startServer();
    map = _Map();
    manager = CircleManager();
    renderer = _Circles();
    circles = CircleController(circleManager: manager, renderer: renderer);
    rasters = RasterLayerController(
        rasterLayerManager: RasterLayerManager(), renderer: _Rasters());
    map.registerOverlayController(circles);
    map.registerOverlayController(rasters);
    tiler = CircleTiler(
        server: server, options: const CircleTilingOptions(minCircleCount: 2));
    circles.tiler = tiler;
    tiler.onTemplate = (template, size) => template == null
        ? map.unmountRasterLayer(CIRCLE_TILE_LAYER_ID)
        : map.mountRasterLayer(
            circleTileRasterLayerState(template, tileSize: size));
    collector = OverlayCollector(updateDebounce: Duration.zero);
  });

  tearDown(() async {
    map.destroy();
    await collector.dispose();
    await server.stop();
  });

  const center = GeoPoint.fromLatLong(35, 139);
  CircleState circle(String id, GeoPoint point) => CircleState(
      id: id, center: point, radiusMeters: 100, fillColor: Color(0xff0000ff));
  CircleState other() =>
      circle('other', const GeoPoint.fromLatLong(35.4, 139.4));

  test(
      'past threshold circles draw in tiles, retain hit testing, and mount a raster',
      () async {
    final first = circle('first', center);
    await map.compositionCircles([first, other()]);
    expect(renderer.added, isEmpty);
    expect(manager.nativeEntities(), isEmpty);
    expect(tiler.isTiled(first.id), isTrue);
    expect(circles.find(center)!.state.id, first.id);
    expect(map.hasCircle(first), isTrue);
    expect(rasters.has(CIRCLE_TILE_LAYER_ID), isTrue);
    await map.clearOverlays();
    expect(map.hasCircle(first), isFalse);
    expect(rasters.has(CIRCLE_TILE_LAYER_ID), isFalse);
    expect(tiler.isTiled(first.id), isFalse);
  });

  test(
      'tiled lookup shares the source, excludes distant ids and includes pending moves',
      () async {
    final first = circle('first', center);
    final far = other();
    await map.compositionCircles([first, far]);
    expect(tiler.states(35, 139, 0), [first]);
    expect(manager.allEntities().map((e) => e.state.id),
        unorderedEquals(['first', 'other']));
    expect(manager.getEntity('first')!.state, same(first));
    final moved = circle('first', const GeoPoint.fromLatLong(35.2, 139.2));
    tiler.update(moved);
    expect(manager.find(center), isNull);
    expect(manager.find(moved.center)!.state, same(moved));
    await tiler.tiles.shapes.flush();
    expect(tiler.states(35, 139, 0), isEmpty);
    expect(manager.find(moved.center)!.state, same(moved));
    expect(manager.removeEntity('first')!.state, same(moved));
    expect(tiler.isTiled('first'), isFalse);
    expect(manager.hasEntity('first'), isFalse);
  });

  test('native ids shadow tile entries and clear detaches the source',
      () async {
    final first = circle('first', center);
    await tiler.route([first, other()]);
    expect(manager.setTiledSource(tiler), isTrue);
    final native = circle('first', center);
    manager.registerEntity(CircleEntity(circle: 'native', state: native));
    expect(manager.allEntities(), hasLength(2));
    expect(manager.find(center)!.circle, 'native');
    manager.removeEntity('first');
    expect(manager.find(center)!.state, same(first));
    manager.clear();
    expect(manager.allEntities(), isEmpty);
    expect(manager.find(center), isNull);
    expect(tiler.isTiled('first'), isTrue);
  });

  test('file-backed tiles return the original id after spatial reordering',
      () async {
    final data = List.generate(
        2001,
        (i) => circle(
            'id-$i', GeoPoint.fromLatLong(35, 50 + ((i * 137) % 2001) * 0.04)));
    await map.compositionCircles(data);
    expect(manager.nativeEntities(), isEmpty);
    for (final i in [0, 512, 1023, 2000]) {
      final point = data[i].center;
      expect(tiler.states(point.latitude, point.longitude, 0), [data[i]]);
      expect(manager.find(point)!.state, same(data[i]));
    }
    expect(manager.removeEntity(data[512].id)!.state, same(data[512]));
    expect(manager.find(data[512].center), isNull);
  });

  test('crossing threshold changes drawing path without repeating onAdded',
      () async {
    final first = circle('first', center);
    final second = other();
    final notifications = <String>[];
    first.onAdded = (state) => notifications.add(state.id);
    second.onAdded = first.onAdded;
    final overlay = CircleOverlay(collector.flow);
    await overlay.render({'first': first}, map);
    expect(renderer.added, ['first']);
    await overlay.render({'first': first, 'other': second}, map);
    expect(renderer.removed, ['first']);
    expect(circles.find(center)!.circle, isNull);
    expect(notifications, ['first', 'other']);
    await overlay.render({'first': first}, map);
    expect(renderer.added, ['first', 'first']);
    expect(circles.find(center)!.circle, 'first');
    expect(notifications, ['first', 'other']);
  });

  test('an in-place change can move from a tile to native drawing', () async {
    final first = circle('first', center);
    await map.compositionCircles([first, other()]);
    first.center = const GeoPoint.fromLatLong(0, 179.9999);
    first.radiusMeters = 2000;
    renderer.refuse = {'first'};
    await map.updateCircle(first);
    expect(tiler.isTiled('first'), isTrue);
    renderer.refuse = {};
    await map.updateCircle(first);
    expect(tiler.isTiled('first'), isFalse);
    expect(tiler.isTiled('other'), isTrue);
    expect(circles.find(first.center)!.circle, 'first');
    expect(renderer.added, ['first']);
  });
}
