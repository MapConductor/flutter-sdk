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

class _Note extends MapContentContribution {
  const _Note(this.label, this.log, {super.key});
  final String label;
  final List<String> log;
  @override
  MapContentEffect createEffect(MapContentContext context) {
    log.add('create $label');
    return _NoteEffect(log);
  }
}

class _NoteEffect extends MapContentEffect {
  _NoteEffect(this.log);
  final List<String> log;
  String? label;
  @override
  void update(_Note contribution) {
    label = contribution.label;
    log.add('update ${contribution.label}');
  }

  @override
  void emit(MapViewScope scope) => log.add('emit $label');
  @override
  void dispose() => log.add('dispose $label');
}

void main() {
  test('contributions keep their effect by position or key and are disposed',
      () async {
    final log = <String>[];
    final map = _Map();
    addTearDown(map.destroy);
    final host = MapContentHost(
      controller: map,
      serviceRegistry: EmptyMapServiceRegistry,
      recompose: () async {},
    );
    await host.reconcile([_Note('a', log), _Note('b', log, key: 'k')]);
    expect(log, ['create a', 'update a', 'create b', 'update b']);
    log.clear();

    // Same positions and key: no new effects; the latest declaration wins.
    await host.reconcile([_Note('a2', log), _Note('b2', log, key: 'k')]);
    expect(log, ['update a2', 'update b2']);
    log.clear();

    // The keyed one survives when the positional one disappears.
    await host.reconcile([_Note('b3', log, key: 'k')]);
    expect(log, ['update b3', 'dispose a2']);
    log.clear();
    host.emit(const ForwardingMapViewScope(_NoScope()));
    expect(log, ['emit b3']);
    log.clear();

    expect(
      () => host.reconcile([_Note('x', log, key: 1), _Note('y', log, key: 1)]),
      throwsStateError,
    );

    await host.dispose();
    expect(log, ['dispose b3']);
    await host.reconcile([_Note('late', log)]);
    expect(log, ['dispose b3']);
  });

  test('unregisterOverlayController removes and destroys a controller', () {
    final map = _Map();
    addTearDown(map.destroy);
    final controller = _Controller();
    map.registerOverlayController(controller);
    expect(map.overlayControllersOf(OverlayKind.Marker), [controller]);
    map.unregisterOverlayController(controller);
    expect(map.overlayControllersOf(OverlayKind.Marker), isEmpty);
    expect(controller.destroyed, isTrue);
  });
}

class _NoScope implements MapViewScope {
  const _NoScope();
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Controller extends SlottedOverlayController<MarkerState, Object> {
  bool destroyed = false;
  @override
  OverlayKind get kind => OverlayKind.Marker;
  @override
  int get zIndex => 0;
  @override
  Future<void> add(List<MarkerState> data) async {}
  @override
  Future<void> update(MarkerState state) async {}
  @override
  Future<void> clear() async {}
  @override
  Object? find(GeoPointInterface position) => null;
  @override
  OverlayHit? resolveTap(GeoPointInterface position) => null;
  @override
  void destroy() => destroyed = true;
}
