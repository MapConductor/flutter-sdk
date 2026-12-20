import 'package:flatter_marker_clustering/flatter_marker_clustering.dart';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Future<void> settle([int ms = 60]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

class _Scope extends ForwardingMapViewScope {
  _Scope() : super(_Sink());
  _Sink get sink => parent as _Sink;
}

class _Sink implements MapViewScope {
  final markerStates = <MarkerState>[];
  final polylineStates = <PolylineState>[];
  final polygonStates = <PolygonState>[];
  final contributions = <MapContentContribution>[];
  @override
  final declared = MapContentDeclarations();
  @override
  void marker(MarkerState state) => markerStates.add(state);
  @override
  void markers(
    Iterable<MarkerState> states, {
    void Function(int total)? onAddStart,
    void Function(int added, int total)? onAddProgress,
    void Function(int total)? onAddEnd,
    Object? progressKey,
  }) => markerStates.addAll(states);
  @override
  void polyline(PolylineState state) => polylineStates.add(state);
  @override
  void polylines(
    Iterable<PolylineState> states, {
    void Function(int total)? onAddStart,
    void Function(int added, int total)? onAddProgress,
    void Function(int total)? onAddEnd,
    Object? progressKey,
  }) => polylineStates.addAll(states);
  @override
  void polygon(PolygonState state) => polygonStates.add(state);
  @override
  void polygons(
    Iterable<PolygonState> states, {
    void Function(int total)? onAddStart,
    void Function(int added, int total)? onAddProgress,
    void Function(int total)? onAddEnd,
    Object? progressKey,
  }) => polygonStates.addAll(states);
  @override
  void contribute(MapContentContribution contribution) =>
      contributions.add(contribution);
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  late FakeMap map;
  late FakeSupport support;
  late MutableMapServiceRegistry registry;
  late MapContentHost host;
  late void Function(MapViewScope) content;
  _Sink? lastRun;

  Future<void> run() async {
    final scope = _Scope();
    content(scope);
    await host.reconcile(scope.sink.contributions);
    host.emit(scope);
    lastRun = scope.sink;
  }

  setUp(() {
    map = FakeMap();
    support = FakeSupport(map);
    registry = MutableMapServiceRegistry()
      ..put(MarkerRenderingSupportKey, support);
    host = MapContentHost(
      controller: map,
      serviceRegistry: registry,
      recompose: run,
    );
  });
  tearDown(() async {
    await host.dispose();
    map.destroy();
  });

  test(
    'a group registers, clusters its markers and leaves with the content',
    () async {
      final markers = sampleMarkers();
      final line = PolylineState(
        points: [
          const GeoPoint.fromLatLong(35, 139),
          const GeoPoint.fromLatLong(35.1, 139.1),
        ],
        id: 'route',
      );
      var declared = true;
      content = (scope) {
        if (declared) {
          scope.markerClusterGroup(
            cameraIdleDebounceMillis: 0,
            markers: markers.take(3).toList(),
            content: (group) {
              group.markers(markers.skip(3));
              group.polyline(line);
            },
          );
        }
      };
      await run();
      expect(lastRun!.markerStates, isEmpty, reason: 'markers go to the group');
      expect(lastRun!.polylineStates, [line], reason: 'others go to the map');
      expect(support.registered, hasLength(1));
      expect(map.overlayControllersOf(OverlayKind.Marker), hasLength(1));
      expect(support.ready, 1);
      await map.notifyMapCameraPosition(camera(12));
      await settle();
      final drawn = support.renderers.single.drawn;
      expect(drawn.keys.where((id) => id.startsWith('cluster_')), hasLength(1));
      expect(drawn.keys, contains('far'));

      // A rebuild with the same declaration keeps the same group.
      await run();
      expect(support.renderers, hasLength(1));

      declared = false;
      await run();
      await settle();
      expect(support.registered, isEmpty);
      expect(map.overlayControllersOf(OverlayKind.Marker), isEmpty);
      expect(drawn, isEmpty);
    },
  );

  test(
    'state writes rebuild the strategy and debug hulls reach the map',
    () async {
      final state = MarkerClusterGroupState(cameraIdleDebounceMillis: 0);
      content = (scope) =>
          scope.markerClusterGroup(state: state, markers: sampleMarkers());
      await run();
      await map.notifyMapCameraPosition(camera(12));
      await settle();
      expect(lastRun!.polygonStates, isEmpty);

      state.debugHullPolygons = true;
      await settle(120);
      expect(lastRun!.polygonStates, hasLength(1));
      expect(
        lastRun!.polygonStates.single.id,
        startsWith('cluster-hull-cluster_'),
      );
      expect(
        support.renderers,
        hasLength(1),
        reason: 'debugHullPolygons is not a strategy key',
      );

      state.minClusterSize = 10;
      await settle(120);
      expect(support.renderers, hasLength(2));
      expect(support.registered, hasLength(1));
      final drawn = support.renderers.last.drawn;
      expect(drawn.keys.where((id) => id.startsWith('cluster_')), isEmpty);
      expect(drawn.keys.where((id) => id.startsWith('near')), hasLength(5));
      expect(support.renderers.first.drawn, isEmpty);
    },
  );

  test(
    'spiderfy legs are emitted as polylines while the fan is open',
    () async {
      final state = MarkerClusterGroupState(
        cameraIdleDebounceMillis: 0,
        spiderfyMinZoom: 10,
      );
      content = (scope) =>
          scope.markerClusterGroup(state: state, markers: sampleMarkers());
      await run();
      await map.notifyMapCameraPosition(camera(12));
      await settle();
      final controller =
          map.overlayControllersOf(OverlayKind.Marker).single
              as StrategyMarkerController<String>;
      final cluster = controller.markerManager.allEntities().firstWhere(
        (e) => e.state.id.startsWith('cluster_'),
      );
      cluster.state.onClick!(cluster.state);
      await settle(120);
      expect(lastRun!.polylineStates, hasLength(5));
      expect(lastRun!.polylineStates.first.id, startsWith('spiderleg_'));
    },
  );

  test('without MarkerRenderingSupport a group draws nothing', () async {
    registry.remove(MarkerRenderingSupportKey);
    host = MapContentHost(
      controller: map,
      serviceRegistry: registry,
      recompose: run,
    );
    content = (scope) => scope.markerClusterGroup(markers: sampleMarkers());
    await run();
    expect(map.overlayControllersOf(OverlayKind.Marker), isEmpty);
  });
}
