import 'dart:math' as math;

import 'package:flatter_marker_clustering/flatter_marker_clustering.dart';
import 'package:flatter_marker_clustering/src/cluster_builder.dart';
import 'package:flatter_marker_clustering/src/cluster_geometry.dart';
import 'package:flatter_marker_clustering/src/spiderfy_layout.dart';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

Future<void> settle([int ms = 60]) =>
    Future<void>.delayed(Duration(milliseconds: ms));

void main() {
  late FakeMap map;
  late FakeRenderer renderer;

  setUp(() {
    map = FakeMap();
    renderer = FakeRenderer(map.holder);
  });
  tearDown(() => map.destroy());

  Future<(MarkerClusterStrategy<String>, StrategyMarkerController<String>)>
  start(MarkerClusterStrategy<String> strategy, double zoom) async {
    final controller = StrategyMarkerController(
      strategy: strategy,
      renderer: renderer,
    );
    map.registerOverlayController(controller);
    await controller.add(sampleMarkers());
    await map.notifyMapCameraPosition(camera(zoom));
    await settle();
    return (strategy, controller);
  }

  test(
    'nearby markers become one cluster marker, distant ones stay single',
    () async {
      await start(
        MarkerClusterStrategy<String>(
          cameraIdleDebounceMillis: 0,
          defaultIcon: const SolidIcon(),
        ),
        12,
      );
      final clusters = renderer.drawn.keys
          .where((id) => id.startsWith('cluster_'))
          .toList();
      expect(clusters, hasLength(1));
      expect(clusters.single, startsWith('cluster_12_'));
      expect(renderer.drawn.keys, contains('far'));
      expect(renderer.drawn.keys.where((id) => id.startsWith('near')), isEmpty);
    },
  );

  test('zooming in splits the cluster into its members', () async {
    final (_, _) = await start(
      MarkerClusterStrategy<String>(
        cameraIdleDebounceMillis: 0,
        defaultIcon: const SolidIcon(),
      ),
      12,
    );
    await map.notifyMapCameraPosition(camera(18, span: 0.01));
    await settle();
    expect(
      renderer.drawn.keys.where((id) => id.startsWith('cluster_')),
      isEmpty,
    );
    expect(
      renderer.drawn.keys.where((id) => id.startsWith('near')),
      hasLength(5),
    );
  });

  test(
    'zoom animation moves members out of the cluster and finishes',
    () async {
      await start(
        MarkerClusterStrategy<String>(
          cameraIdleDebounceMillis: 0,
          enableZoomAnimation: true,
          zoomAnimationDurationMillis: 50,
          defaultIcon: const SolidIcon(),
        ),
        12,
      );
      await map.notifyMapCameraPosition(camera(18, span: 0.01));
      await settle(250);
      expect(
        renderer.drawn.keys.where((id) => id.startsWith('cluster_')),
        isEmpty,
      );
      final near = sampleMarkers().first;
      expect(
        renderer.drawn['near0']!.latitude,
        closeTo(near.position.latitude, 1e-9),
      );
    },
  );

  test('a cluster tap reaches onClusterClick with its member ids', () async {
    MarkerCluster? clicked;
    final (strategy, controller) = await start(
      MarkerClusterStrategy<String>(
        cameraIdleDebounceMillis: 0,
        onClusterClick: (cluster) => clicked = cluster,
        defaultIcon: const SolidIcon(),
      ),
      12,
    );
    final cluster = controller.markerManager.allEntities().firstWhere(
      (e) => e.state.id.startsWith('cluster_'),
    );
    expect(map.dispatchGeoMarkerClick(cluster.state.position), isTrue);
    expect(clicked!.count, 5);
    expect(clicked!.markerIds.toSet(), {for (var i = 0; i < 5; i++) 'near$i'});
    expect(strategy.hasSourceMarker('far'), isTrue);
  });

  test(
    'spiderfy fans members out above its zoom and closes on a second tap',
    () async {
      final changes = <bool>[];
      final (strategy, controller) = await start(
        MarkerClusterStrategy<String>(
          cameraIdleDebounceMillis: 0,
          spiderfyMinZoom: 10,
          onSpiderfyChange: changes.add,
          defaultIcon: const SolidIcon(),
        ),
        12,
      );
      final cluster = controller.markerManager.allEntities().firstWhere(
        (e) => e.state.id.startsWith('cluster_'),
      );
      cluster.state.onClick!(cluster.state);
      await settle();
      final clones = renderer.drawn.keys
          .where((id) => id.startsWith('spider_'))
          .toList();
      expect(clones, hasLength(5));
      expect(strategy.spiderfyLegsFlow.value, hasLength(5));
      expect(changes, [true]);
      // The fan is laid out in screen pixels around the cluster marker.
      final centre = map.holder.toScreenOffset(cluster.state.position)!;
      for (final id in clones) {
        final p = map.holder.toScreenOffset(renderer.drawn[id]!)!;
        expect((p - centre).distance, greaterThan(40));
        expect((p - centre).distance, lessThan(200));
      }
      cluster.state.onClick!(cluster.state);
      await settle();
      expect(
        renderer.drawn.keys.where((id) => id.startsWith('spider_')),
        isEmpty,
      );
      expect(strategy.spiderfyLegsFlow.value, isEmpty);
      expect(changes, [true, false]);
    },
  );

  test('a moved source marker re-clusters through update', () async {
    final markers = sampleMarkers();
    final strategy = MarkerClusterStrategy<String>(
      cameraIdleDebounceMillis: 0,
      defaultIcon: const SolidIcon(),
    );
    final controller = StrategyMarkerController(
      strategy: strategy,
      renderer: renderer,
    );
    map.registerOverlayController(controller);
    await controller.add(markers);
    await map.notifyMapCameraPosition(camera(12));
    await settle();
    expect(renderer.drawn.keys, contains('far'));
    final far = markers.last;
    far.position = const GeoPoint.fromLatLong(35.002, 139.002);
    await controller.update(far);
    await settle();
    expect(renderer.drawn.keys, isNot(contains('far')));
    final cluster = controller.markerManager.allEntities().firstWhere(
      (e) => e.state.id.startsWith('cluster_'),
    );
    expect((cluster.state.extra as MarkerCluster).count, 6);
  });

  test('clearOverlays removes strategy markers', () async {
    await start(
      MarkerClusterStrategy<String>(
        cameraIdleDebounceMillis: 0,
        defaultIcon: const SolidIcon(),
      ),
      12,
    );
    expect(renderer.drawn, isNotEmpty);
    await map.clearOverlays();
    expect(renderer.drawn, isEmpty);
  });

  group('ClusterBuilder', () {
    final builder = ClusterBuilder(
      geometry: ClusterGeometry(HexGeocell.defaultGeocell()),
      clusterRadiusPx: 90,
      tileSize: 256,
    );
    test('shrinks the radius at low zoom with a floor', () {
      expect(builder.effectiveClusterRadiusPx(12), 90);
      expect(builder.effectiveClusterRadiusPx(5), closeTo(45, 1e-9));
      expect(builder.effectiveClusterRadiusPx(1), closeTo(31.5, 1e-9));
    });
    test('cluster ids embed the rounded zoom and the cell', () {
      expect(
        builder.buildClusterId(const ClusterCell(x: 3, y: -1), 11.6),
        'cluster_12_3_-1',
      );
    });
  });

  test('SpiderfyLayout keeps members apart and off the cluster', () {
    final offsets = SpiderfyLayout().compute(
      count: 2,
      markerSizePx: 52,
      marginPx: 8,
      obstacles: const [],
    );
    expect(offsets, hasLength(2));
    expect(offsets[0].dx, greaterThan(0));
    expect(offsets[1].dx, lessThan(0));
    final gap = (offsets[0] - offsets[1]).distance;
    expect(gap, greaterThanOrEqualTo(60 - 1e-6));
    for (final offset in offsets) {
      expect(
        math.sqrt(offset.dx * offset.dx + offset.dy * offset.dy),
        greaterThanOrEqualTo(68 - 1),
      );
    }
  });
}
