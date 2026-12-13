import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

class _State extends MapViewState<String> {
  _State({super.initialCameraPosition, super.optimisticCameraUpdate});
  @override
  final id = 'test';
  @override
  String mapDesignType = 'default';
}

class _Holder implements MapViewHolderInterface<Object?, Object?> {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Controller implements MapViewControllerInterface {
  @override
  final holder = _Holder();
  final moves = <(MapCameraPosition, int?)>[];
  final bounds = <(GeoRectBounds, int)>[];
  @override
  void moveCamera(MapCameraPosition p) => moves.add((p, null));
  @override
  void animateCamera(MapCameraPosition p, int duration) =>
      moves.add((p, duration));
  @override
  void fitBounds(GeoRectBounds b, int padding) => bounds.add((b, padding));
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const tokyo = GeoPoint.fromLatLong(35, 139),
      osaka = GeoPoint.fromLatLong(34, 135);
  final initial =
      MapCameraPosition(position: tokyo, zoom: 14, bearing: 20, tilt: 30);
  test('unattached updates are stored and applied on attach', () {
    final state = _State(initialCameraPosition: initial);
    state.fitBounds(GeoRectBounds());
    state.moveCameraTo(osaka, durationMillis: 300);
    expect(state.getMapViewHolder(), isNull);
    final controller = _Controller();
    state.attachController(controller);
    final (p, duration) = controller.moves.single;
    expect(p.position, osaka);
    expect((p.zoom, p.bearing, p.tilt), (14, 20, 30));
    expect(duration, isNull);
    expect(controller.bounds, isEmpty);
    expect(state.getMapViewHolder(), same(controller.holder));
  });
  test('null and zero move immediately, nonzero animates', () {
    final state = _State(initialCameraPosition: initial);
    final ctrl = _Controller();
    state.attachController(ctrl, moveToInitialCamera: false);
    for (final d in [null, 0, 300]) {
      state.moveCameraTo(osaka, durationMillis: d);
    }
    expect(ctrl.moves.map((e) => e.$2), [null, null, 300]);
    expect(state.cameraPosition, same(initial));
    final b = GeoRectBounds();
    state.fitBounds(b, padding: 24);
    expect(ctrl.bounds.single, (b, 24));
    state.setCameraPositionInternal(ctrl.moves.last.$1);
    expect(state.cameraPosition.position, osaka);
    expect(ctrl.moves, hasLength(3));
  });
  test('optimistic updates are immediate and still delegated', () {
    final state =
        _State(initialCameraPosition: initial, optimisticCameraUpdate: true);
    final ctrl = _Controller();
    state.attachController(ctrl, moveToInitialCamera: false);
    state.moveCameraTo(osaka, durationMillis: 300);
    expect(ctrl.moves.single, (state.cameraPosition, 300));
    expect(state.cameraPosition.position, osaka);
  });
  test('detach only releases the attached controller', () {
    final old = _Controller(), current = _Controller();
    final state = _State();
    state.attachController(old, moveToInitialCamera: false);
    state.attachController(current, moveToInitialCamera: false);
    state.detachController(old);
    state.moveCameraTo(osaka);
    expect(current.moves, hasLength(1));
    state.detachController(current);
    state.moveCameraTo(tokyo);
    expect(state.getMapViewHolder(), isNull);
    expect(current.moves, hasLength(1));
    expect(old.moves, isEmpty);
  });
}
