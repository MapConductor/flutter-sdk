import 'dart:async';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

class _Holder extends MapViewHolderInterface<Object, Object> {
  @override
  final mapView = Object();
  @override
  final map = Object();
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

class _Renderer extends PolygonOverlayRendererInterface<String> {
  _Renderer(this.events, this.manager);
  final List<String> events;
  final PolygonManager<String> manager;
  Set<String> fail = {};
  Completer<void>? waitOnAdd;
  Completer<void>? addEntered;
  bool failRemoval = false;

  @override
  Future<List<String?>> onAdd(List<PolygonOverlayRendererInterfaceAddParamsInterface> data) async {
    addEntered?.complete();
    final wait = waitOnAdd;
    if (wait != null) await wait.future;
    return [
      for (final item in data)
        if (fail.contains(item.state.id)) null else _created(item.state.id),
    ];
  }

  String _created(String id) {
    events.add('native:$id');
    return 'native:$id';
  }

  @override
  List<String?> onChange(List<PolygonOverlayRendererInterfaceChangeParamsInterface<String>> data) {
    return [
      for (final item in data)
        _changed(item.current.polygon!, item.current.state.id),
    ];
  }

  String _changed(String handle, String id) {
    events.add('change:$id');
    return handle;
  }

  @override
  void onRemove(List<PolygonEntityInterface<String>> data) {
    if (failRemoval) throw StateError('remove failed');
    events.addAll(data.map((entity) => 'remove:${entity.state.id}'));
  }

  @override
  void onPostProcess() => events.add('post:${manager.allEntities().length}');
}

const position = GeoPoint.fromLatLong(0.5, 0.5);
const points = [
  GeoPoint.fromLatLong(0, 0),
  GeoPoint.fromLatLong(0, 1),
  GeoPoint.fromLatLong(1, 1),
  GeoPoint.fromLatLong(1, 0),
];

void main() {
  test(
      'initialization is delivered once even when registration is late or reentrant',
      () {
    for (final late in [true, false]) {
      final controller = _Map();
      var calls = 0;
      if (late) controller.notifyMapInitialized();
      controller.setMapInitializedListener(() {
        calls++;
        controller.notifyMapInitialized();
      });
      controller.notifyMapInitialized();
      controller.setMapInitializedListener(() => calls++);
      controller.notifyMapInitialized();
      expect(calls, 1);
      controller.destroy();
    }
  });

  test('removed or destroyed listeners do not receive initialization', () {
    final controller = _Map();
    var calls = 0;
    controller.setMapInitializedListener(() => calls++);
    controller.setMapInitializedListener(null);
    controller.notifyMapInitialized();
    controller.destroy();
    controller.setMapInitializedListener(() => calls++);
    expect(calls, 0);
  });

  late _Map map;
  late PolygonManager<String> manager;
  late PolygonController<String> polygons;
  late _Renderer renderer;
  late List<String> events;
  late OverlayCollector<PolygonState> collector;
  late PolygonOverlay overlay;

  PolygonState state(String id) => PolygonState(
        id: id,
        points: points,
        onAdded: (state) => events.add('onAdded:${state.id}'),
      );

  setUp(() {
    events = [];
    map = _Map();
    manager = PolygonManager();
    renderer = _Renderer(events, manager);
    polygons = PolygonController(polygonManager: manager, renderer: renderer);
    map.registerOverlayController(polygons);
    collector = OverlayCollector(updateDebounce: Duration.zero);
    overlay = PolygonOverlay(collector.flow);
  });

  tearDown(() async {
    map.destroy();
    await collector.dispose();
  });

  test('composition, renderer admission, and onAdded use the normal path',
      () async {
    final a = state('a');
    final b = state('b');
    await overlay.render({'a': a, 'b': b}, map);
    expect(
        events, ['native:a', 'native:b', 'post:2', 'onAdded:a', 'onAdded:b']);
    expect(map.hasPolygon(a), isTrue);
    events.clear();
    a.fillColor = Color(0xff0000ff);
    await map.updatePolygon(a);
    await overlay.render({'a': a, 'b': b}, map);
    expect(events, ['change:a', 'post:2', 'post:2']);
  });

  test(
      'failed admission is retried and removal followed by re-add notifies again',
      () async {
    final a = state('a');
    final b = state('b');
    renderer.fail = {'b'};
    final both = {'a': a, 'b': b};
    await overlay.render(both, map);
    expect(map.hasPolygon(b), isFalse);
    expect(events, ['native:a', 'post:1', 'onAdded:a']);
    renderer.fail = {};
    events.clear();
    await overlay.render(both, map);
    expect(events, ['native:b', 'post:2', 'onAdded:b']);
    await overlay.render({'a': a}, map);
    events.clear();
    await overlay.render(both, map);
    expect(events, ['native:b', 'post:2', 'onAdded:b']);
  });

  test('failed removal leaves the handle registered for retry', () async {
    final a = state('a');
    await map.compositionPolygons([a]);
    renderer.failRemoval = true;
    await expectLater(map.compositionPolygons([]), throwsStateError);
    expect(map.hasPolygon(a), isTrue);
    renderer.failRemoval = false;
    await map.clearOverlays();
    expect(map.hasPolygon(a), isFalse);
    expect(events.skip(events.length - 2), ['remove:a', 'post:0']);
  });

  test('tap resolution is side-effect free and dispatch routes exactly once',
      () async {
    final a = state('a')..onClick = (_) => events.add('state');
    map.setOnPolygonClickListener((_) => events.add('controller'));
    map.setMapClickListener((_) => events.add('map'));
    await map.compositionPolygons([a]);
    events.clear();
    final hit = polygons.resolveTap(position);
    expect(events, isEmpty);
    hit!.dispatch();
    expect(events, ['state', 'controller']);
    events.clear();
    map.dispatchTap(position);
    expect(events, ['state', 'controller']);
    events.clear();
    a.clickable = false;
    map.dispatchTap(position);
    expect(events, ['map']);
  });

  test('a write during an asynchronous add remains eligible for update',
      () async {
    final entered = Completer<void>();
    final wait = Completer<void>();
    renderer.addEntered = entered;
    renderer.waitOnAdd = wait;
    final a = state('a');
    final add = map.compositionPolygons([a]);
    await entered.future;
    a.fillColor = Color(0xff0000ff);
    final update = map.updatePolygon(a);
    wait.complete();
    await add;
    await update;
    expect(events, ['native:a', 'post:1', 'change:a', 'post:1']);
  });

  test('destroy during a pending add disposes the returned handle', () async {
    final entered = Completer<void>();
    final wait = Completer<void>();
    renderer.waitOnAdd = wait;
    final add = map.compositionPolygons([state('a')]);
    renderer.addEntered = entered;
    await entered.future;
    map.destroy();
    wait.complete();
    await add;
    expect(events, ['native:a', 'remove:a']);
    expect(manager.allEntities(), isEmpty);
  });
}
