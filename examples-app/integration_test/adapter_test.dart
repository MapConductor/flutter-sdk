import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('circle files preserve draw order and release on replacement', (
    tester,
  ) async {
    final directory = Directory(
      '${Directory.systemTemp.path}/mapconductor-circle-geometry',
    );
    Set<String> files() => directory.existsSync()
        ? directory.listSync().map((f) => f.path).toSet()
        : {};
    final before = files();
    final server = await LocalTileServer.startServer();
    final tiles = CircleTileSet(server: server);
    try {
      final circles = List.generate(
        2001,
        (i) => CircleState(
          id: 'circle-$i',
          center: GeoPoint.fromLatLong(42, -71 + (2000 - i) * .000001),
          radiusMeters: 10,
          fillColor: Color(i == 2000 ? 0xff00ff00 : 0xffff0000),
          strokeWidth: 0,
          zIndex: i,
        ),
      );
      const request = TileRequest(x: 0, y: 0, z: 0);
      await tiles.setCircles(circles.take(2000).toList());
      final red = await tiles.renderer.renderTile(request);
      expect(red, isNotNull);
      expect(files().difference(before), isEmpty);
      await tiles.setCircles(circles);
      expect(files().difference(before), hasLength(1));
      final green = await tiles.renderer.renderTile(request);
      expect(green, isNotNull);
      expect(green, isNot(orderedEquals(red!)));
      final originalFiles = files().difference(before);
      await tiles.setCircles(circles.take(2000).toList());
      expect(files().difference(before), originalFiles);
      expect(tiles.has('circle-2000'), isFalse);
      expect(await tiles.renderer.renderTile(request), orderedEquals(red));
      await tiles.setCircles(circles);
      expect(files().difference(before), originalFiles);
      expect(await tiles.renderer.renderTile(request), orderedEquals(green!));
      tiles.remove('circle-2000');
      await tiles.shapes.flush();
      expect(await tiles.renderer.renderTile(request), orderedEquals(red));
      await tiles.setCircles([]);
      expect(files().difference(before), isEmpty);
    } finally {
      tiles.dispose();
      await server.stop();
    }
  });

  testWidgets('native overlays, taps and loopback tiles survive a style reload', (
    tester,
  ) async {
    const center = GeoPoint.fromLatLong(35.681236, 139.767125);
    const east = GeoPoint.fromLatLong(35.681236, 139.777125);
    const west = GeoPoint.fromLatLong(35.681236, 139.757125);
    const north = GeoPoint.fromLatLong(35.691236, 139.767125);
    const south = GeoPoint.fromLatLong(35.671236, 139.767125);
    const style =
        '{"version":8,"sources":{},"layers":[{"id":"base","type":"background","paint":{"background-color":"#e7edf4"}}]}';
    final errors = <Object>[];
    final ready = Completer<MapLibreViewController>();
    final state = MapLibreViewState(
      mapDesignType: MapLibreDesign(id: 'test', styleJsonURL: style),
      initialCameraPosition: MapCameraPosition(position: center, zoom: 14),
    );
    var clicks = 0;
    final marker = MarkerState(
      id: 'pin',
      position: center,
      draggable: true,
      onClick: (_) => clicks++,
    );
    Widget view({bool declarative = false}) => MaterialApp(
      restorationScopeId: 'integration',
      home: Scaffold(
        body: MapLibreMapView(
          state: state,
          restorationId: 'map-test',
          markerTiling: const MarkerTilingOptions(minMarkerCount: 1),
          circleTiling: const CircleTilingOptions(minCircleCount: 2),
          content: declarative ? (scope) => scope.marker(marker) : null,
          onMapReady: ready.complete,
          onError: (error, _) => errors.add(error),
        ),
      ),
    );

    await tester.pumpWidget(view(declarative: true));
    for (var i = 0; i < 100 && !ready.isCompleted && errors.isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(errors, isEmpty);
    final controller = await ready.future.timeout(const Duration(seconds: 30));
    var initialized = 0;
    controller.setMapInitializedListener(() => initialized++);
    expect(initialized, 1);
    controller.setMapInitializedListener(() => initialized++);
    expect(ResourceProvider.getDensity(), tester.view.devicePixelRatio);
    expect(
      ResourceProvider.getDisplayMetrics().widthPixels,
      tester.view.physicalSize.width.round(),
    );
    MapDriverConformance.checkZoomConverter(const ZoomAltitudeConverter());
    MapDriverConformance.checkCascadeOrder();
    MapDriverConformance.checkCapabilityDeclarations(state.serviceRegistry);
    MapDriverConformance.checkOverlaySlots(
      OverlayKind.values.expand(controller.overlayControllersOf).toList(),
    );
    expect(controller.overlayTileActivity(OverlayKind.Circle), hasLength(1));
    expect(controller.overlayTileActivity(OverlayKind.Marker), isEmpty);
    final native = controller.map;

    expect(controller.markers.getEntity(marker.id)?.tiling, isFalse);
    final projected = await controller.holder.toScreenOffsetAsync(center);
    final inverse = await controller.holder.fromScreenOffset(projected);
    expect(inverse.latitude, closeTo(center.latitude, .0001));
    expect(inverse.longitude, closeTo(center.longitude, .0001));
    final iconPixel = math.Point(projected.dx, projected.dy - 18);
    for (var i = 0; i < 20; i++) {
      final features = await native.queryRenderedFeatures(iconPixel, [
        'markers-layer',
      ], null);
      if (features.isNotEmpty) break;
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(
      await native.queryRenderedFeatures(iconPixel, [
        'markers-layer',
      ], null),
      isNotEmpty,
    );
    final tapped = await controller.holder.fromScreenOffset(
      Offset(iconPixel.x, iconPixel.y),
    );
    await controller.tap(iconPixel, mapLibreLatLng(tapped));
    expect(clicks, 1);
    expect(
      (await controller.holder.visibleRegion()).bounds.contains(center),
      isTrue,
    );

    await tester.pumpWidget(view());
    for (var i = 0; i < 50 && controller.hasMarker(marker); i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(controller.hasMarker(marker), isFalse);
    await controller.compositionMarkers([marker]);
    await controller.compositionCircles([
      CircleState(
        id: 'circle',
        center: east,
        radiusMeters: 300,
        fillColor: Color(0x801e67b1),
      ),
    ]);
    await controller.compositionPolygons([
      PolygonState(
        id: 'polygon',
        points: [west, north, south],
        fillColor: Color(0x805754bb),
      ),
    ]);
    await controller.compositionPolylines([
      PolylineState(
        id: 'line',
        points: [north, east],
        strokeColor: Color(0xfff16a29),
        strokeWidth: 4,
      ),
    ]);
    await controller.compositionGroundImages([
      GroundImageState(
        id: 'ground',
        bounds: GeoRectBounds(
          southWest: west,
          northEast: const GeoPoint.fromLatLong(35.686236, 139.762125),
        ),
        image: const MapLibreDefaultMarkerIcon().toBitmapIcon().bitmap,
      ),
    ]);
    expect(
      await native.getLayerIds(),
      containsAll([
        'circle-layer',
        'polygon-fill-layer-0',
        'polyline-layer',
        'mc-gimg-lyr-ground',
      ]),
    );

    marker.draggable = false;
    await controller.compositionMarkers([marker]);
    expect(controller.markers.getEntity(marker.id)?.tiling, isTrue);
    final template = controller.markers.markerTileSet!.template!;
    final tile = Uri.parse(
      template
          .replaceAll('{z}', '0')
          .replaceAll('{x}', '0')
          .replaceAll('{y}', '0'),
    );
    final client = HttpClient();
    addTearDown(client.close);
    final response = await (await client.getUrl(tile)).close();
    expect(response.statusCode, 200);
    final bytes = await response.expand((chunk) => chunk).toList();
    expect(bytes.take(4), [137, 80, 78, 71]);
    expect(await native.getLayerIds(), contains('raster-layer-marker-tiles'));

    final requests = <String, Completer<HttpHeaders>>{};
    Future<HttpServer> listen() async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      server.listen((request) async {
        final received = requests[request.uri.pathSegments.first];
        if (received != null && !received.isCompleted) {
          received.complete(request.headers);
        }
        request.response.headers.contentType = ContentType('image', 'png');
        request.response.add(transparentTilePng);
        await request.response.close();
      });
      return server;
    }

    Future<HttpHeaders> fetch(
      HttpServer server,
      String id,
      String path,
      String? token,
    ) async {
      final received = requests[path] = Completer<HttpHeaders>();
      await controller.mountRasterLayer(
        RasterLayerState(
          id: id,
          userAgent: token == null ? '' : 'MapConductor-$token',
          extraHeaders: token == null ? null : {'X-Map-Test': token},
          source: RasterLayerSource.UrlTemplate(
            template: 'http://127.0.0.1:${server.port}/$path/{z}/{x}/{y}.png',
            tileSize: 256,
          ),
        ),
      );
      return received.future.timeout(const Duration(seconds: 15));
    }

    final first = await listen();
    final second = await listen();
    final initial = await fetch(first, 'first', 'initial', 'one');
    expect(initial.value('user-agent'), 'MapConductor-one');
    expect(initial.value('x-map-test'), 'one');
    final other = await fetch(second, 'second', 'other', 'two');
    expect(other.value('x-map-test'), 'two');
    final updated = await fetch(first, 'first', 'updated', 'three');
    expect(updated.value('x-map-test'), 'three');
    await controller.unmountRasterLayer('first');
    final cleared = await fetch(first, 'plain', 'cleared', null);
    expect(cleared.value('x-map-test'), isNull);
    expect(cleared.value('user-agent'), isNot('MapConductor-three'));
    await controller.unmountRasterLayer('plain');
    await controller.unmountRasterLayer('second');

    final rasterServer = await LocalTileServer.startServer();
    addTearDown(rasterServer.stop);
    final probe = _RasterProbe();
    rasterServer.register('probe', probe);
    await controller.mountRasterLayer(
      RasterLayerState(
        id: 'probe',
        source: RasterLayerSource.UrlTemplate(
          template: rasterServer.urlTemplate('probe', 256),
          tileSize: 256,
        ),
      ),
    );
    await probe.requested.future.timeout(const Duration(seconds: 15));
    await controller.unmountRasterLayer('probe');

    final styleMutations = state.serviceRegistry.get(
      VectorStyleMutationSupportKey,
    )!;
    expect(
      styleMutations.apply([
        const StyleMutation.AddLayer(
          'test-style',
          '{"type":"background","paint":{"background-opacity":0}}',
          'base',
        ),
        const StyleMutation.SetPaint(
          'test-style',
          'background-opacity',
          '0.1',
          '0',
        ),
      ]),
      isEmpty,
    );
    for (var i = 0; i < 20; i++) {
      if ((await native.getLayerIds()).contains('test-style')) break;
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(await native.getLayerIds(), contains('test-style'));
    styleMutations.clear();
    expect(
      styleMutations.apply([
        const StyleMutation.SetPaint(
          'circle-layer',
          'fill-opacity',
          '0.5',
          '1',
        ),
      ]),
      isEmpty,
    );

    final changes = <String>[];
    controller.setMapDesignTypeChangeListener(
      (design) => changes.add(design.id),
    );
    expect(changes, isEmpty);
    expect(state.getMapViewHolder(), same(controller.holder));
    state.mapDesignType = MapLibreDesign(id: 'from-state', styleJsonURL: style);
    expect(changes, ['from-state']);
    changes.clear();
    controller.setMapDesignType(
      MapLibreDesign(
        id: 'second',
        styleJsonURL: style
            .replaceFirst('#e7edf4', '#dbe7d2')
            .replaceFirst('"base"', '"second-base"'),
      ),
    );
    expect(changes, ['second']);
    expect(state.mapDesignType.id, 'second');
    const saver = MapLibreMapViewSaver();
    final savedState = saver.restore(saver.save(state));
    expect(
      savedState.mapDesignType.styleJsonURL,
      state.mapDesignType.styleJsonURL,
    );
    expect(savedState.cameraPosition.equals(state.cameraPosition), isTrue);
    expect(savedState.getMapViewHolder(), isNull);
    final restored = Completer<void>();
    var notifications = 0;
    final removeListener = controller.addStyleLoadedListener(() {
      if (++notifications == 2) restored.complete();
    });
    await tester.pumpWidget(view());
    for (var i = 0; i < 100 && !restored.isCompleted && errors.isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(errors, isEmpty);
    await restored.future.timeout(const Duration(seconds: 15));
    removeListener();
    expect(
      await native.getLayerIds(),
      containsAll([
        'second-base',
        'raster-layer-marker-tiles',
        'mc-gimg-lyr-ground',
        'polygon-fill-layer-0',
      ]),
    );
    final layers = await native.getLayerIds();
    expect(
      layers.indexOf('mc-gimg-lyr-ground'),
      lessThan(layers.indexOf('polygon-fill-layer-0')),
    );
    expect(
      layers.indexOf('polygon-fill-layer-0'),
      lessThan(layers.indexOf('circle-layer')),
    );
    expect(
      layers.indexOf('raster-layer-marker-tiles'),
      lessThan(layers.indexOf('markers-layer')),
    );
    await controller.compositionCircles([
      CircleState(
        id: 'circle',
        center: east,
        radiusMeters: 300,
        fillColor: Color(0x801e67b1),
      ),
      CircleState(
        id: 'west-circle',
        center: west,
        radiusMeters: 300,
        fillColor: Color(0x805754bb),
      ),
    ]);
    final withCircleTiles = await native.getLayerIds();
    expect(
      withCircleTiles.indexOf('raster-layer-mc-circle-tiles'),
      greaterThan(withCircleTiles.indexOf('polygon-fill-layer-0')),
    );
    expect(
      withCircleTiles.indexOf('raster-layer-mc-circle-tiles'),
      lessThan(withCircleTiles.indexOf('circle-layer')),
    );

    await controller.handleMoveCamera(
      MapCameraPosition(position: east, zoom: 15, bearing: 25),
    );
    for (
      var i = 0;
      i < 20 && (native.cameraPosition!.zoom - 14).abs() > .01;
      i++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final camera = await controller.syncCamera();
    expect(camera?.zoom, closeTo(15, .01));
    expect(camera?.bearing, closeTo(25, .01));
    expect(camera?.visibleRegion?.nearLeft, isNotNull);

    final animationEvents = <String>[];
    final animated = MarkerState(
      id: 'animation',
      position: east,
      animation: MarkerAnimation.Drop,
      onAnimateStart: (_) => animationEvents.add('start'),
      onAnimateEnd: (_) => animationEvents.add('end'),
    );
    await controller.compositionMarkers([animated]);
    expect(animationEvents, ['start']);
    for (int i = 0; i < 60 && animationEvents.length < 2; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(animationEvents, ['start', 'end']);
    expect(animated.getAnimation(), isNull);
    expect(controller.markers.getEntity(animated.id)?.tiling, isFalse);

    await controller.clearOverlays();
    expect(controller.hasMarker(marker), isFalse);
    expect(
      await native.getLayerIds(),
      isNot(contains('raster-layer-marker-tiles')),
    );
    expect(initialized, 1);
    expect(errors, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 3)));
}

class _RasterProbe extends TileProviderInterface {
  final requested = Completer<void>();
  @override
  Uint8List renderTile(TileRequest request, {bool Function()? isCancelled}) {
    if (!requested.isCompleted) requested.complete();
    return transparentTilePng;
  }
}
