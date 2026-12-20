import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flatter_sdk_core/src/tileserver/tile_png_encoder.dart';

class _Holder extends MapViewHolderInterface<Object, Object> {
  @override
  final map = Object();
  @override
  final mapView = Object();
  @override
  Offset? toScreenOffset(GeoPointInterface position) =>
      Offset(position.longitude * 100, -position.latitude * 100);
}

class _Map extends BaseMapViewController {
  @override
  final _Holder holder = _Holder();
  @override
  void moveCamera(MapCameraPosition position) {}
  @override
  void animateCamera(MapCameraPosition position, int duration) {}
  @override
  void fitBounds(GeoRectBounds bounds, int padding) {}
  @override
  bool dispatchMarkerTap(GeoPointInterface position) =>
      dispatchGeoMarkerClick(position);
}

class _Icon implements MarkerIconInterface {
  const _Icon();
  @override
  Offset get anchor => const Offset(0.5, 1);
  @override
  Offset get infoAnchor => const Offset(0.5, 0);
  @override
  double get iconSize => 48;
  @override
  double get scale => 1;
  @override
  bool get debug => false;
  @override
  BitmapIcon toBitmapIcon() => BitmapIcon(
      bitmap: encodeTilePng(1, 1, Uint8List.fromList([255, 0, 0, 255])),
      anchor: anchor,
      size: const Size(1, 1));
}

class _Renderer extends MarkerOverlayRendererInterface<String> {
  _Renderer(this.holder, this.events);

  @override
  final _Holder holder;
  final List<String> events;

  @override
  List<String?> onAdd(List<MarkerOverlayRendererInterfaceAddParamsInterface> data) {
    return [
      for (final item in data) _add(item),
    ];
  }

  String _add(MarkerOverlayRendererInterfaceAddParamsInterface item) {
    expect(item.bitmapIcon.anchor, const Offset(0.5, 1));
    events.add('native:${item.state.id}');
    return item.state.id;
  }

  @override
  List<String?> onChange(List<MarkerOverlayRendererInterfaceChangeParamsInterface<String>> data) {
    events.addAll(data.map((item) => 'change:${item.current.state.id}'));
    return [for (final item in data) item.current.marker];
  }

  @override
  void onAnimate(MarkerEntityInterface<String> entity) {
    animateStartListener?.call(entity.state);
    animateEndListener?.call(entity.state);
  }

  @override
  void onRemove(List<MarkerEntityInterface<String>> data) {
    events.addAll(data.map((item) => 'remove:${item.state.id}'));
  }

  @override
  void onPostProcess() {}
}

class _MarkerController extends AbstractMarkerController<String> {
  _MarkerController(_Renderer renderer, {MarkerTileSet? tileSet})
      : super(
          renderer: renderer,
          markerTileSet: tileSet,
          markerManager: MarkerManager(),
          defaultIcon: const _Icon(),
        );
}

class _ViewportStrategy extends AbstractViewportStrategy<String> {
  _ViewportStrategy() : super(defaultIcon: const _Icon());

  @override
  Future<void> onCameraChanged(MapCameraPosition camera,
      MarkerOverlayRendererInterface<String> renderer) async {
    final bounds = camera.visibleRegion?.bounds;
    if (bounds == null || bounds.isEmpty) return;
    await onAdd(
        markerManager.allEntities().map((entity) => entity.state).toList(),
        bounds,
        renderer);
  }
}

class _RetryRenderer extends _Renderer {
  _RetryRenderer(super.holder, super.events);

  bool admit = true;

  @override
  List<String?> onAdd(List<MarkerOverlayRendererInterfaceAddParamsInterface> data) =>
      admit ? super.onAdd(data) : List.filled(data.length, null);
}

class _PendingIcon extends _Icon implements RasterizedMarkerIcon {
  final gate = Completer<MarkerIconInterface>();
  @override
  Future<MarkerIconInterface> get ready => gate.future;
  @override
  bool whenImageLoaded(void Function() listener) {
    ready.then((_) => listener());
    return true;
  }

  @override
  BitmapIcon toBitmapIcon() {
    expect(gate.isCompleted, isTrue);
    return super.toBitmapIcon();
  }
}

class _LoadingIcon extends _Icon implements ImageLoadingMarkerIcon {
  late void Function() _listener;

  @override
  bool whenImageLoaded(void Function() listener) {
    _listener = listener;
    return true;
  }

  void load() => _listener();
}

class _StrategyRenderer extends _Renderer {
  _StrategyRenderer(super.holder, super.events);
  @override
  void onPostProcess() => events.add('post');
}

/// Takes every state into one cluster: no state gets an entity.
class _OneClusterStrategy implements MarkerRenderingStrategyInterface<String> {
  @override
  final markerManager = MarkerManager<String>.defaultManager();
  @override
  void clear() => markerManager.clear();
  @override
  Future<bool> onAdd(List<MarkerState> data, GeoRectBounds viewport,
          MarkerOverlayRendererInterface<String> renderer) async =>
      true;
  @override
  Future<bool> onUpdate(MarkerState state, GeoRectBounds viewport,
          MarkerOverlayRendererInterface<String> renderer) async =>
      true;
  @override
  Future<void> onCameraChanged(MapCameraPosition cameraPosition,
      MarkerOverlayRendererInterface<String> renderer) async {}
}

MapCameraPosition _camera(double longitude) => MapCameraPosition(
    position: GeoPoint.fromLatLong(0, longitude),
    zoom: 16,
    visibleRegion: VisibleRegion(
        bounds: GeoRectBounds(
            southWest: GeoPoint.fromLatLong(-1, longitude - 1),
            northEast: GeoPoint.fromLatLong(1, longitude + 1))));

void main() {
  late List<String> events;
  late _Map map;
  late _MarkerController markers;
  late OverlayCollector<MarkerState> collector;

  setUp(() {
    events = [];
    map = _Map();
    markers = _MarkerController(_Renderer(map.holder, events));
    map.registerOverlayController(markers);
    collector = OverlayCollector(updateDebounce: Duration.zero);
  });

  tearDown(() async {
    map.destroy();
    await collector.dispose();
  });

  const point = GeoPoint.fromLatLong(0, 0);

  test('marker admission and animation reach the renderer and callbacks',
      () async {
    final marker = MarkerState(
      id: 'm',
      position: point,
      animation: MarkerAnimation.Drop,
      onAnimateStart: (_) => events.add('start'),
      onAnimateEnd: (_) => events.add('end'),
      onAdded: (_) => events.add('added'),
    );
    final overlay = MarkerOverlay(collector.flow);
    await overlay.render({'m': marker}, map);
    expect(map.hasMarker(marker), isTrue);
    expect(events, ['native:m', 'start', 'end', 'added']);
    events.clear();
    marker.animate(MarkerAnimation.Bounce);
    await map.updateMarker(marker);
    expect(events, ['change:m', 'start', 'end']);
  });

  test('marker tap is delivered once and nonclickable markers let taps through',
      () async {
    final marker = MarkerState(
        id: 'm',
        position: point,
        onClick: (_) => events.add('marker'),
        draggable: true);
    map.setMapClickListener((_) => events.add('map'));
    await map.compositionMarkers([marker]);
    events.clear();
    map.dispatchTap(point);
    expect(events, ['marker']);
    events.clear();
    marker.clickable = false;
    expect(markers.find(point)?.state, same(marker));
    map.dispatchTap(point);
    expect(events, ['map']);
    markers.dispatchDragStart(marker);
    expect(markers.isDragging(marker), isTrue);
    markers.dispatchDragEnd(marker);
    expect(markers.isDragging(marker), isFalse);
  });

  test(
      'tile routing admits static markers and moves draggable markers to native',
      () async {
    final server = await LocalTileServer.startServer();
    addTearDown(server.stop);
    final templates = <String?>[];
    final tileSet = MarkerTileSet(
        server: server,
        defaultIcon: const _Icon(),
        options: const MarkerTilingOptions(minMarkerCount: 1),
        onTemplateChanged: templates.add);
    final controller =
        _MarkerController(_Renderer(map.holder, events), tileSet: tileSet);
    addTearDown(controller.destroy);
    final marker = MarkerState(id: 'marker', position: point);
    await controller.add([marker]);
    expect(controller.getEntity(marker.id)?.tiling, isTrue);
    expect(events, isEmpty);
    final firstTemplate = templates.single!;
    final client = HttpClient();
    addTearDown(client.close);
    final uri = Uri.parse(firstTemplate
        .replaceAll('{z}', '0')
        .replaceAll('{x}', '0')
        .replaceAll('{y}', '0'));
    final response = await (await client.getUrl(uri)).close();
    expect(response.statusCode, HttpStatus.ok);
    final bytes = await response.fold(BytesBuilder(), (buffer, chunk) {
      buffer.add(chunk);
      return buffer;
    });
    final image = MarkerTileImage.decodePng(bytes.takeBytes())!;
    expect(image.width, 256);
    expect(image.rgba.any((channel) => channel != 0), isTrue);
    marker.position = const GeoPoint.fromLatLong(1, 2);
    await controller.update(marker);
    await tileSet.flush();
    expect(templates.last, isNot(firstTemplate));

    marker.draggable = true;
    await controller.update(marker);
    expect(controller.getEntity(marker.id)?.tiling, isFalse);
    expect(tileSet.isTiled(marker.id), isFalse);
    expect(events, ['native:marker']);
    await controller.clear();
    expect(templates.last, isNull);
  });

  test(
      'strategy buffers compositions, reconciles the viewport and clears in order',
      () async {
    final view = _Map();
    addTearDown(view.destroy);
    final strategy = _ViewportStrategy();
    final controller = StrategyMarkerController(
        strategy: strategy, renderer: _StrategyRenderer(view.holder, events));
    view.registerOverlayController(controller);
    await view.compositionMarkers([MarkerState(id: 'stale', position: point)]);
    await view.clearOverlays();
    await view.notifyMapCameraPosition(_camera(0));
    expect(events.where((event) => event.startsWith('native:')), isEmpty);

    final east =
        MarkerState(id: 'east', position: const GeoPoint.fromLatLong(0, 5));
    final west = MarkerState(
        id: 'west', position: point, onClick: (_) => events.add('click:west'));
    events.clear();
    await view.compositionMarkers([west, east]);
    expect(events, ['native:west', 'post']);
    expect(view.hasMarker(east), isTrue);
    expect(controller.getEntity(east.id)?.isRendered, isFalse);
    expect(view.dispatchGeoMarkerClick(point), isTrue);
    expect(events.last, 'click:west');
    events.clear();
    await view.notifyMapCameraPosition(_camera(5));
    expect(events, ['remove:west', 'native:east', 'post']);
    expect(controller.getEntity(west.id)?.marker, isNull);

    events.clear();
    await view.clearOverlays();
    expect(events.take(2), unorderedEquals(['remove:west', 'remove:east']));
    expect(events.skip(2), ['post']);
    expect(strategy.markerManager.allEntities(), isEmpty);
    events.clear();
    await view.compositionMarkers([east]);
    expect(events, ['native:east', 'post']);
  });

  test(
      'strategy reports the states it takes, those a cluster swallows too, '
      'and the ones held for the first camera when it comes', () async {
    final heard = <String>[];
    final remove = OverlayAddedListeners.add(
        (states) => heard.addAll(states.map((state) => state.id)));
    addTearDown(remove);
    final controller = StrategyMarkerController(
        strategy: _OneClusterStrategy(),
        renderer: _StrategyRenderer(map.holder, events));
    MarkerState marker(String id) => MarkerState(
        id: id, position: point, onAdded: (s) => events.add('added:${s.id}'));
    final m1 = marker('m1');
    final m2 = marker('m2');
    await controller.add([m1]); // no camera yet: held
    expect(events, isEmpty);
    await controller.onCameraChanged(_camera(0));
    expect(events, ['added:m1']);
    await controller.add([m1, m2]);
    await controller.add([m1, m2]); // the same list again is not an add
    expect(events, ['added:m1', 'added:m2']);
    expect(heard, ['m1', 'm2']);
    await controller.add([m2]);
    await controller.add([m1, m2]); // left and came back: added again
    await controller.clear(); // calls nothing
    await controller.add([m2]);
    expect(events.where((event) => event.startsWith('added:')),
        ['added:m1', 'added:m2', 'added:m1', 'added:m2']);
  });

  test('native tags distinguish managed and unmanaged markers', () async {
    final target = DefaultMarkerEventController(markers);
    final targets = [target];
    final marker = MarkerState(
        id: 'native',
        position: point,
        onClick: (_) => events.add('click:native'));
    await markers.add([marker]);
    events.clear();
    expect(targets.dispatchNativeMarkerClick(null), isFalse);
    expect(targets.dispatchNativeMarkerClick(7), isFalse);
    expect(targets.dispatchNativeMarkerClick('outside'), isFalse);
    expect(targets.dispatchNativeMarkerClick(marker.id), isTrue);
    marker.clickable = false;
    expect(targets.dispatchNativeMarkerClick(marker.id), isTrue);
    expect(events, ['click:native']);
  });

  test(
      'viewport switch hides tiles before promotion and restores after removal',
      () async {
    final manager = MarkerManager<String>();
    final marker = MarkerState(id: 'promoted', position: point);
    manager.registerEntity(MarkerEntity(
        marker: null, state: marker, isRendered: true, tiling: true));
    final promoted = Completer<void>();
    final toggle = MarkerViewportSwitch(
        markerManager: manager,
        renderer: _StrategyRenderer(map.holder, events),
        defaultMarkerIcon: const _Icon().toBitmapIcon(),
        semaphore: Mutex(),
        policy: MarkerViewportPolicy(
            settleDelayMillis: 0,
            onModeChanged: (native, count) {
              if (native && count == 1) promoted.complete();
            }),
        setTileLayerVisible: (visible) => events.add('tiles:$visible'),
        invalidateTiles: () => events.add('invalidate'));
    addTearDown(toggle.destroy);
    toggle.onCameraChanged(_camera(0));
    await promoted.future;
    expect(toggle.nativeCount, 1);
    expect(manager.getEntity(marker.id)?.tiling, isFalse);
    expect(events, ['tiles:false', 'native:promoted', 'post']);
    events.clear();
    await toggle.retract();
    expect(manager.getEntity(marker.id)?.tiling, isTrue);
    expect(manager.getEntity(marker.id)?.marker, isNull);
    expect(events, ['remove:promoted', 'post', 'invalidate', 'tiles:true']);
  });

  test('recomposition updates click handlers without republishing a tile',
      () async {
    final server = await LocalTileServer.startServer();
    addTearDown(server.stop);
    final templates = <String?>[];
    final tileSet = MarkerTileSet(
        server: server,
        defaultIcon: const _Icon(),
        options: const MarkerTilingOptions(minMarkerCount: 1),
        onTemplateChanged: templates.add);
    final controller =
        _MarkerController(_Renderer(map.holder, events), tileSet: tileSet);
    addTearDown(controller.destroy);
    final original = MarkerState(
        id: 'same', position: point, onClick: (_) => events.add('old'));
    await controller.add([original]);
    final next = MarkerState(
        id: original.id, position: point, onClick: (_) => events.add('new'));
    await controller.add([original, next]);
    expect(templates, hasLength(1));
    expect(controller.getEntity(next.id)?.state, same(next));
    expect(tileSet.tiledStates().single, same(next));
    controller.dispatchClick(controller.findClickable(point)!.state);
    expect(events, ['new']);
  });

  test('native removal precedes tile publication and failed promotion retries',
      () async {
    final server = await LocalTileServer.startServer();
    addTearDown(server.stop);
    final tileSet = MarkerTileSet(
        server: server,
        defaultIcon: const _Icon(),
        options: const MarkerTilingOptions(minMarkerCount: 1),
        onTemplateChanged: (template) =>
            events.add(template == null ? 'unmount' : 'mount'));
    final renderer = _RetryRenderer(map.holder, events);
    final controller = _MarkerController(renderer, tileSet: tileSet);
    addTearDown(controller.destroy);
    final marker = MarkerState(id: 'moving', position: point, draggable: true);
    await controller.add([marker]);
    marker.draggable = false;
    await controller.add([marker]);
    expect(events, ['native:moving', 'remove:moving', 'mount']);
    events.clear();

    renderer.admit = false;
    marker.draggable = true;
    await controller.update(marker);
    expect(controller.getEntity(marker.id)?.tiling, isTrue);
    expect(tileSet.isTiled(marker.id), isTrue);
    expect(events, isEmpty);
    renderer.admit = true;
    await controller.update(marker);
    await tileSet.flush();
    expect(controller.getEntity(marker.id)?.marker, 'moving');
    expect(events, ['native:moving', 'unmount']);
  });

  test('an asynchronous icon load publishes a new tile version', () async {
    final server = await LocalTileServer.startServer();
    addTearDown(server.stop);
    final templates = <String?>[];
    final tileSet = MarkerTileSet(
        server: server,
        defaultIcon: const _Icon(),
        options: const MarkerTilingOptions(minMarkerCount: 1),
        onTemplateChanged: templates.add);
    final controller =
        _MarkerController(_Renderer(map.holder, events), tileSet: tileSet);
    addTearDown(controller.destroy);
    final icon = _LoadingIcon();
    final state = MarkerState(id: 'image', position: point, icon: icon);
    await controller.add([state]);
    icon.load();
    await controller.update(state);
    await tileSet.flush();
    expect(templates, hasLength(2));
    expect(templates.last, isNot(templates.first));
  });

  test('composition and replacement wait for local icon rasterization',
      () async {
    final controller = _MarkerController(_Renderer(map.holder, events));
    addTearDown(controller.destroy);
    final first = _PendingIcon();
    final state = MarkerState(id: 'pin', position: point, icon: first);
    final initial = controller.add([state]);
    await Future<void>.delayed(Duration.zero);
    expect(events, isEmpty);
    first.gate.complete(first);
    await initial;
    expect(events, ['native:pin']);
    final next = _PendingIcon();
    state.icon = next;
    final update = controller.update(state);
    await Future<void>.delayed(Duration.zero);
    expect(events, ['native:pin']);
    next.gate.complete(next);
    await update;
    expect(events, ['native:pin', 'change:pin']);
  });
}
