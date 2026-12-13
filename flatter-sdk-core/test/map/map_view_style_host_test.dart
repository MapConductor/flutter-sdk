import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apply_style_mutations_test.dart' show RecordingStyleTarget;

class _Holder extends MapViewHolderInterface<Object, Object> {
  @override
  final map = Object();
  @override
  final mapView = Object();
  @override
  Offset? toScreenOffset(GeoPointInterface position) => null;
}

class _Controller extends BaseMapViewController {
  @override
  final holder = _Holder();
  final moves = <MapCameraPosition>[];
  final durations = <int>[];

  @override
  void moveCamera(MapCameraPosition position) => moves.add(position);
  @override
  void animateCamera(MapCameraPosition position, int duration) {
    moves.add(position);
    durations.add(duration);
  }

  @override
  void fitBounds(GeoRectBounds bounds, int padding) {}
}

class _RecordingStyle implements MapViewStyle {
  _RecordingStyle(this.key, this.calls, this.takesUpdates);

  @override
  final String key;
  final List<String> calls;
  final bool Function()? takesUpdates;

  @override
  MapStyleInstallation install(MapStyleHost host) {
    calls.add('install($key)');
    void dispose() => calls.add('dispose($key)');
    final accepts = takesUpdates;
    if (accepts == null) return MapStyleInstallation.of(dispose);
    return _Installation(dispose, (next) {
      calls.add('update($key -> ${next.key})');
      return accepts();
    });
  }
}

class _Installation extends MapStyleInstallation {
  _Installation(this._dispose, this._update);
  final void Function() _dispose;
  final bool Function(MapViewStyle) _update;

  @override
  void dispose() => _dispose();
  @override
  bool update(MapViewStyle next) => _update(next);
}

class _MutationStyle implements MapViewStyle {
  const _MutationStyle(this.key, this.changes);
  @override
  final String key;
  final List<StyleMutation> changes;

  @override
  MapStyleInstallation install(MapStyleHost host) {
    final support = host.serviceRegistry.get(VectorStyleMutationSupportKey)!;
    void apply(List<StyleMutation> mutations) {
      host.report(support
          .apply(mutations)
          .map((mutation) => mutation.propertyName)
          .toList());
    }

    apply(changes);
    return _Installation(
      support.clear,
      (next) {
        if (next is! _MutationStyle) return false;
        apply(next.changes);
        return true;
      },
    );
  }
}

class _Design extends MapDesignTypeInterface<String> {
  _Design(this.id);
  @override
  final String id;
  @override
  String getValue() => id;
}

class _State extends MapViewState<_Design> {
  _State(this.mapDesignType, {super.optimisticCameraUpdate});

  @override
  final id = 'map';
  @override
  _Design mapDesignType;
}

void main() {
  test('style effect retains its host until the state or controller changes',
      () {
    final controller = _Controller(), state = _State(_Design('base'));
    final calls = <String>[], style = _RecordingStyle('one', calls, null);
    final effect = MapViewStyleEffect();
    for (int i = 0; i < 2; i++)
      effect.apply(state: state, controller: controller, style: style);
    expect(calls, ['install(one)']);
    effect.apply(state: state, controller: _Controller(), style: style);
    effect.dispose();
    effect.dispose();
    expect(calls,
        ['install(one)', 'dispose(one)', 'install(one)', 'dispose(one)']);
  });

  late _Controller controller;
  late MapViewStyleHost host;
  late MutableMapServiceRegistry registry;
  late List<String> calls;
  late List<String> logs;

  _RecordingStyle style(String key, {bool takesUpdates = true}) =>
      _RecordingStyle(key, calls, () => takesUpdates);

  setUp(() {
    controller = _Controller();
    registry = MutableMapServiceRegistry();
    host = MapViewStyleHost(registry, controller);
    calls = [];
    logs = [];
    final previous = MapDiagnostics.sink;
    MapDiagnostics.sink = MapDiagnosticsSink(logs.add);
    addTearDown(() {
      host.dispose();
      controller.destroy();
      MapDiagnostics.sink = previous;
    });
  });

  test('first style installs and the same key never updates or reinstalls', () {
    host.apply(style('a'));
    expect(calls, ['install(a)']);
    host.apply(style('a'));
    expect(calls, ['install(a)']);
  });

  test('changed key tries in-place update and remembers the new key', () {
    host.apply(style('a'));
    host.apply(style('b'));
    host.apply(style('b'));
    expect(calls, ['install(a)', 'update(a -> b)']);
  });

  test('refusal disposes the old style before installing the new one', () {
    host.apply(style('a', takesUpdates: false));
    host.apply(style('b'));
    expect(calls, ['install(a)', 'update(a -> b)', 'dispose(a)', 'install(b)']);
  });

  test('an installation without an update handler is replaced', () {
    host.apply(_RecordingStyle('a', calls, null));
    host.apply(style('b'));
    expect(calls, ['install(a)', 'dispose(a)', 'install(b)']);
  });

  test('null removes the installed style once', () {
    host.apply(style('a'));
    host.apply(null);
    host.apply(null);
    expect(calls, ['install(a)', 'dispose(a)']);
  });

  test('repeated refusal logs once and successful update resets the count', () {
    var take = false;
    _RecordingStyle changing(String key) =>
        _RecordingStyle(key, calls, () => take);
    for (var i = 0; i < 8; i++) {
      host.apply(changing('first$i'));
    }
    expect(logs.single, contains('refused 5 updates'));
    take = true;
    host.apply(changing('accepted'));
    take = false;
    for (var i = 0; i < 5; i++) {
      host.apply(changing('second$i'));
    }
    expect(logs, hasLength(2));
  });

  test('style load notifies immediately if ready and stops when disposed', () {
    controller.notifyStyleLoaded();
    final subscription = host.onStyleLoaded(() => calls.add('loaded'));
    controller.notifyStyleLoaded();
    subscription.dispose();
    controller.notifyStyleLoaded();
    expect(calls, ['loaded', 'loaded']);
  });

  test(
      'registry, mutation store and loaded events restore live style end to end',
      () {
    final renderer = RecordingStyleTarget()..isReady = false;
    final store = StyleMutationStore(
        (mutations) => applyStyleMutations(renderer, mutations));
    final registration =
        registry.register(VectorStyleMutationSupportKey, store);
    final reload = host.onStyleLoaded(store.onStyleLoaded);
    addTearDown(reload.dispose);
    addTearDown(registration.dispose);
    host.apply(const _MutationStyle('first', [
      StyleMutation.SetPaint('roads', 'line-color', '"#fff"', '"#888"'),
    ]));
    expect(renderer.calls, isEmpty);
    expect(logs, isEmpty);
    renderer.isReady = true;
    controller.notifyStyleLoaded();
    expect(renderer.calls, ['paint roads line-color="#fff"']);
    final diagnostics = <String>[];
    host.apply(
        const _MutationStyle('second', [
          StyleMutation.SetPaint('gone', 'line-color', '"#f00"', 'null'),
          StyleMutation.SetLayout(
              'labels', 'visibility', '"none"', '"visible"'),
        ]),
        onDiagnostics: diagnostics.addAll);
    expect(renderer.calls, [
      'paint roads line-color="#fff"',
      'paint roads line-color="#888"',
      'layout labels visibility="none"'
    ]);
    expect(diagnostics, ['line-color']);
    host.apply(null);
    expect(renderer.calls.last, 'layout labels visibility="visible"');
  });

  test('vector style exposes the original URL and restores the original design',
      () async {
    final original = _Design('https://example.invalid/basemap.json');
    final state = _State(original);
    final support = VectorStyleAsDesign(state,
        urlOf: (design) => design.id, designFor: (url, _) => _Design(url));
    registry.put(VectorStyleSupportKey, support);
    support.showStyle('http://127.0.0.1/docs/one');
    support.showStyle('http://127.0.0.1/docs/two');
    expect(state.mapDesignType.id, 'http://127.0.0.1/docs/two');
    expect(host.vectorStyleUrl, original.id);
    support.clearStyle();
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(state.mapDesignType, same(original));
  });

  test('remount cancels pending restoration and later app design choice wins',
      () async {
    final original = _Design('original');
    final state = _State(original);
    var installs = 0;
    final support = VectorStyleAsDesign(state, designFor: (url, _) {
      installs++;
      return _Design(url);
    });
    support.showStyle('style');
    support.clearStyle();
    support.showStyle('style');
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(installs, 1);
    expect(state.mapDesignType.id, 'style');
    final appChoice = _Design('new');
    state.mapDesignType = appChoice;
    support.clearStyle();
    await Future<void>.delayed(const Duration(milliseconds: 120));
    expect(state.mapDesignType, same(appChoice));
  });

  test(
      'view state resolves a partial camera before delegation and waits for readback',
      () {
    final state = _State(_Design('base'));
    final baseline = MapCameraPosition(
        position: const GeoPoint.fromLatLong(35, 139),
        zoom: 12,
        bearing: 40,
        tilt: 30);
    state.setCameraPositionInternal(baseline);
    state.attachController(controller);
    expect(controller.moves, [baseline]);
    state.moveCameraTo(
        MapCameraPosition(
          position: const GeoPoint.fromLatLong(36, 140),
          bearing: 0,
        ),
        durationMillis: 250);
    final requested = controller.moves.last;
    expect(requested.zoom, 12);
    expect(requested.tilt, 30);
    expect(requested.bearing, 0);
    expect(controller.durations.single, 250);
    expect(state.cameraPosition, same(baseline));
    state.setCameraPositionInternal(requested);
    expect(state.cameraPosition, same(requested));
  });
  test(
      'optimistic state updates immediately and stale detach preserves the new holder',
      () {
    final state = _State(_Design('base'), optimisticCameraUpdate: true);
    state.attachController(controller, moveToInitialCamera: false);
    expect(controller.moves, isEmpty);
    const next = GeoPoint.fromLatLong(30, 120);
    state.moveCameraTo(next);
    expect(state.cameraPosition.position, next);
    final replacement = _Controller();
    addTearDown(replacement.destroy);
    state.attachController(replacement);
    state.detachController(controller);
    expect(state.getMapViewHolder(), same(replacement.holder));
    expect(replacement.moves.single.position, next);
  });
}
