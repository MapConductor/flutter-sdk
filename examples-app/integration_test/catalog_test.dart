import 'dart:math' as math;

import 'package:flatter_for_maplibre/flatter_for_maplibre.dart'
    show
        GeoPoint,
        InfoBubble,
        DefaultMarkerIcon,
        MapCameraPosition,
        MarkerEntityInterface,
        OverlayKind,
        StrategyMarkerController,
        BaseMapViewController,
        MapLibreViewController,
        POLYGON_TILE_LAYER_ID,
        POLYLINE_TILE_LAYER_ID,
        CIRCLE_TILE_LAYER_ID;
import 'package:flatter_for_googlemaps/flatter_for_googlemaps.dart'
    show GoogleMapViewController;
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    show MarkerId;
import 'package:flatter_marker_clustering/flatter_marker_clustering.dart'
    show MarkerCluster;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:mapconductor_examples/catalog.dart';
import 'package:mapconductor_examples/main.dart';

const provider = String.fromEnvironment(
  'MAP_PROVIDER',
  defaultValue: 'maplibre',
);
const google = provider == 'googlemap';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const live = bool.fromEnvironment('LIVE');
  const selection = String.fromEnvironment('ONLY');
  testWidgets('${google ? 'Google Maps' : 'MapLibre'} catalog', (tester) async {
    final failures = <String>[];
    // Per-page outcome, also handed to the host (`flutter drive` writes it to
    // build/integration_response_data.json): on the web debugPrint stays in
    // the browser console.
    final results = <String, String>{};
    binding.reportData = {'pages': results};
    void record(String id, String line) {
      results[id] = line;
      debugPrint(line);
    }

    for (final id in catalog.keys) {
      if (selection.isNotEmpty && !selection.split(',').contains(id)) continue;
      debugPrint('BEGIN $id');
      final key = GlobalKey<DemoState>();
      try {
        if (id == 'map-basic') {
          await testStores(tester, live);
          record(
            id,
            'PASS map-basic Hawaii · 25 stores · selection and dismissal',
          );
        } else if (id == 'marker-postoffice-cluster') {
          final summary = await testPostOfficeCluster(tester, live);
          record(id, 'PASS marker-postoffice-cluster $summary');
        } else {
          await tester.pumpWidget(
            MaterialApp(
              home: Demo(id, key: key, local: !live),
            ),
          );
          final s = key.currentState!;
          Future<void> until(
            bool Function() condition, [
            int ticks = 160,
          ]) async {
            for (var i = 0; i < ticks && s.error == null && !condition(); i++) {
              await tester.pump(const Duration(milliseconds: 100));
            }
            if (s.error != null) throw StateError(s.error!);
            if (!condition()) throw StateError('timeout: ${s.status}');
          }

          await until(() => s.ready && (!s.sync || s.other != null));
          await tester.pump(const Duration(milliseconds: 200));
          void check(bool valid, String why) {
            if (!valid) throw StateError(why);
          }

          // MapLibre: the style's layer ids. Google: the map objects the
          // plugin was handed (see googleIds).
          final ids = google
              ? await googleIds(tester, s.c)
              : await layerIds(tester, s.map);
          Future<void> tapPoint(GeoPoint point) async {
            await s.c.tapAt(point);
            await tester.pump(const Duration(milliseconds: 250));
          }

          if (id == 'geojson-basic') check(s.count == 1, 'Dubai polygon');
          if (id == 'kml-layer') check(s.count == 5, 'KML');
          if (id == 'pmtiles' && !google) {
            await until(() => (s.archives?.hits['florence'] ?? 0) > 0);
            var found = false;
            for (int i = 0; i < 80; i++) {
              if ((await s.map.queryRenderedFeaturesInRect(
                const Rect.fromLTWH(0, 0, 2000, 2000),
                ['buildings', 'roads-major', 'roads-minor'],
                null,
              )).isNotEmpty) {
                found = true;
                break;
              }
              await tester.pump(const Duration(milliseconds: 100));
            }
            check(found, 'no rendered PMTiles');
          }
          if (id == 'antenna-horizons') {
            check(s.count == 723800, 'antenna count');
            // The SDK's circles report onAddEnd once all are on the map.
            final start = DateTime.now();
            await until(() => s.antennaAddEnds > 0, 1200);
            check(s.antennaAddEnds > 0, 'antenna circles not added');
            debugPrint(
              'ANTENNA added in '
              '${DateTime.now().difference(start).inMilliseconds} ms',
            );
            final ends = s.antennaAddEnds;
            await tester.tap(find.byIcon(Icons.filter_list));
            await tester.pump(const Duration(milliseconds: 400));
            await tester.pump(const Duration(milliseconds: 400));
            await tester.tap(find.byKey(const ValueKey('carrier-0')));
            await tester.pump(const Duration(milliseconds: 500));
            await until(
              () => s.count == 524231 && s.antennaAddEnds > ends,
              1200,
            );
            check(s.antennaAddEnds > ends, 'antenna filter not drawn');
          }
          if (s.bulk && id != 'gbif-japan')
            check(
              s.count > 0 &&
                  (google
                      ? ids.isNotEmpty
                      : s.layerIds.isNotEmpty &&
                            s.layerIds.every(ids.contains)),
              'empty data: ${s.status} $ids',
            );
          if (id.contains('bubble'))
            await until(() => find.byType(InfoBubble).evaluate().isNotEmpty);
          if (google) {
            // polygon:<id> etc. are native plugin objects, tile:<id> the tile
            // overlays (shapes drawn as tiles when there are many).
            bool has(String prefix) => ids.any((i) => i.startsWith(prefix));
            if (id.startsWith('polygon') || id == 'rectangle')
              check(
                has('polygon:') || has('tile:$POLYGON_TILE_LAYER_ID'),
                'missing polygons $ids',
              );
            if (id.startsWith('polyline'))
              check(
                has('polyline:') || has('tile:$POLYLINE_TILE_LAYER_ID'),
                'missing lines $ids',
              );
            if (id == 'circle')
              check(
                has('polygon:circle-') || has('tile:$CIRCLE_TILE_LAYER_ID'),
                'missing circle $ids',
              );
            if (id == 'groundImage')
              check(has('ground:campus'), 'missing campus $ids');
            if (id.startsWith('raster-'))
              check(has('tile:tiles#'), 'missing tiles $ids');
            if (s.vectorPage || id == 'offline-map' || id == 'pmtiles')
              check(
                s.status.contains(mapLibreStyleOnly) ||
                    id == 'offline-map' ||
                    s.status.startsWith('USGS'),
                'style note: ${s.status}',
              );
          } else {
            if (id.startsWith('polygon') || id == 'rectangle')
              check(
                ids.any((i) => i.startsWith('polygon-fill-layer-')) &&
                    ids.any((i) => i.startsWith('polygon-outline-layer-')),
                'missing polygon fill or outline',
              );
            if (id.startsWith('polyline'))
              check(ids.contains('polyline-layer'), 'missing lines');
            if (id == 'circle')
              check(ids.contains('circle-layer'), 'missing circle');
            if (id == 'groundImage')
              check(ids.contains('mc-gimg-lyr-campus'), 'missing campus');
            if (id.startsWith('raster-'))
              check(ids.contains('raster-layer-tiles'), 'missing tiles');
            if (id == 'pmtiles')
              check(ids.contains('earth'), 'no Earth layer $ids');
          }
          if (id == 'raster-header')
            await until(() => s.status.contains('$provider-0'));
          if (id == 'ui-settings') {
            await tester.tap(find.byKey(const ValueKey('scrollGesture')));
            await tester.pumpAndSettle();
            check(s.state.uiSettings.zoomGesture, 'independent gestures');
          } else if (id == 'boston-buildings') {
            final before = s.count;
            await tester.tap(find.text('1.6 × 2.2 km'));
            await tester.pump();
            await until(() => !s.busy);
            check(s.count > before, 'downtown area');
          } else if (id == 'boston-roads') {
            await tester.tap(find.text('Overlap check'));
            await tester.pump();
            await until(() => !s.busy, 600);
            check(s.c.markerEntity('overlap-marker') != null, 'overlap');
          } else if (id == 'pmtiles' && google) {
            // No style for the vector archive; the raster archive is a
            // raster layer read from the archive server.
            await tester.tap(find.text('Raster (Mt. Whitney)'));
            await tester.pump();
            await until(() => s.alternate && !s.busy);
            await until(() => (s.archives?.hits['whitney'] ?? 0) > 0);
          } else if (id == 'pmtiles') {
            await tester.tap(find.text('Select area…'));
            await tester.pump();
            await until(() => s.selecting && !s.busy);
            await tester.tap(find.text('Download'));
            await tester.pump();
            await until(() => !s.selecting && !s.busy, 600);
            check(s.archives!.saved['florence']!.root.isNotEmpty, 'saved MVT');
            await tester.pumpAndSettle();
            final previous = s.archives!.hits['florence']!;
            await tester.tap(find.text('✈ Airplane mode'));
            await tester.pump();
            await until(
              () =>
                  s.offline &&
                  !s.busy &&
                  s.archives!.hits['florence']! > previous,
            );
            if (live)
              check(
                (await s.archives!.glyph('0-255.pbf'))?.isNotEmpty ?? false,
                'offline glyphs',
              );
            await tester.pumpAndSettle();
            await tester.tap(find.text('✈ Airplane mode ON'));
            await tester.pump();
            await until(() => !s.offline && !s.busy);
            await tester.pumpAndSettle();
            await tester.tap(find.text('Raster (Mt. Whitney)'));
            await tester.pump();
            await until(() => s.alternate && !s.busy);
            await until(() => (s.archives?.hits['whitney'] ?? 0) > 0);
            await tester.tap(find.text('Select area…'));
            await tester.pump();
            await until(() => s.selecting && !s.busy);
            await tester.tap(find.text('Download'));
            await tester.pump();
            await until(() => !s.selecting && !s.busy, 600);
            check(s.archives!.saved['whitney']!.root.isNotEmpty, 'saved WebP');
            await tester.pumpAndSettle();
            final hits = s.archives!.hits['whitney']!;
            await tester.tap(find.text('✈ Airplane mode'));
            await tester.pump();
            await until(
              () => s.offline && !s.busy && s.archives!.hits['whitney']! > hits,
            );
          } else if (s.inspectionPage) {
            if (id.startsWith('marker-postoffice') || id == 'heatmap-overlay')
              check(s.count == 24526, 'post offices');
            if (id == 'kml-layer' || id == 'geojson-layer')
              check(
                find.textContaining('Tap a feature').evaluate().isNotEmpty,
                'properties',
              );
          } else if (id == 'raster-layer') {
            check(s.rasterOpacity == .75, 'initial opacity');
            await tester.tap(find.byType(Slider));
            await tester.pump(const Duration(milliseconds: 300));
            await until(() => !s.busy);
            check(s.rasterOpacity < .7, 'opacity slider');
          } else if (id == 'groundImage') {
            check(
              s.campus.corners.length == 2 && s.campus.frame.points.length == 5,
              'ground frame',
            );
            await tester.tap(find.byType(Slider));
            await tester.pump(const Duration(milliseconds: 300));
            check(s.campus.image.opacity < .9, 'campus opacity');
          } else if (id == 'offline-map') {
            await tester.tap(find.text('Select area…'));
            await tester.pump();
            await until(() => !s.busy && s.selecting);
            check(s.c.markerCount == 2, 'selection handles');
            await tester.tap(find.text('Download'));
            await tester.pump();
            await until(
              () => !s.busy && !s.selecting && s.package.length > 0,
              1200,
            );
            check(s.package.length >= 15, 'zoom range');
            if (!google) {
              // The offline style reads the package; Google has no style.
              await tester.pumpAndSettle();
              await tester.tap(find.text('✈ Airplane mode'));
              await until(() => s.offline && s.package.hits > 0);
            }
          } else if (s.vectorPage && google) {
            check(s.status == mapLibreStyleOnly, 'style note ${s.status}');
          } else if (s.vectorPage) {
            check(
              ids.contains('airport-taxiway') && ids.length > 200,
              'Shortbread layers',
            );
            if (id == 'vector-style') {
              check(s.vectorOptions.roads.length > 50, 'roads');
              await s.lightness(.55);
              check(s.vectorOptions.lightness == .55, 'road lightness');
            } else {
              await tester.tap(find.widgetWithText(FilterChip, 'Water'));
              await tester.pumpAndSettle();
              check(s.vectorOptions.hidden.contains(0), 'water');
              await tester.pump(const Duration(seconds: 2));
            }
          } else if (id == 'gbif-japan') {
            check(find.text('Birds').evaluate().isNotEmpty, 'taxon');
            await tester.tap(find.text('Species'));
            await tester.pumpAndSettle();
            check(s.biodiversity.species, 'measure');
            if (const String.fromEnvironment('MC_CLOUD_ENDPOINT').isEmpty) {
              check(
                find.textContaining('This page needs').evaluate().isNotEmpty &&
                    s.count == 0,
                'proxy missing',
              );
            }
          } else if (s.sync) {
            await tester.ensureVisible(find.text('Finland'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('Finland'));
            await until(
              () =>
                  (s.state.cameraPosition.zoom - 5).abs() < .05 &&
                  (s.mirror.cameraPosition.zoom - 5).abs() < .05,
            );
            s.rightActive = true;
            s.mirror.moveCameraTo(s.mirror.cameraPosition.copy(zoom: 7));
            await until(() => (s.state.cameraPosition.zoom - 7).abs() < .05);
          } else if (s.bubble) {
            final m = s.pinsModel;
            final n = switch (id) {
              'marker-basic' => 16,
              'marker-label-position' => 9,
              'marker-animation' => 2,
              'multiple-info-bubbles' => 3,
              _ => 1,
            };
            check(m.items.length == n && s.c.markerCount == n, 'marker count');
            if (id.contains('bubble'))
              check(m.selected.length == n, 'initial bubbles');
            if (id == 'styled-info-bubble') {
              check(
                find.byType(Slider).evaluate().length == 2,
                'style sliders',
              );
              await tester.tap(find.byType(Slider).last);
              await tester.pumpAndSettle();
              check(m.values[1] != 1, 'scale');
            } else if (id == 'marker-label-position') {
              final marker = m.items[1];
              final icon = marker.icon as DefaultMarkerIcon;
              final label = icon.tileParts().label!;
              final pt = await s.c.screenOffset(marker.position);
              final pixel = math.Point<double>(
                pt.dx + label.centerOffsetX,
                pt.dy + label.centerOffsetY,
              );
              check(label.centerOffsetY < -icon.iconSize, 'label above pin');
              check(find.text('信州大学').evaluate().isEmpty, 'no widget overlay');
              await s.c.tapPixel(pixel);
              await tester.pump();
              check(m.selected.contains(1), 'tap bitmap label');
              // The bubble comes with the next run of the map's content.
              await bubbleWithin(tester, shown: true, why: 'label bubble');
            } else if (id == 'marker-animation') {
              for (final marker in m.items) {
                check(marker.getAnimation() == null, 'autoplay');
                marker.onClick!(marker);
                check(marker.getAnimation() == marker.extra, 'animation');
              }
            } else {
              await tapPoint(const GeoPoint.fromLatLong(0, -60));
              check(m.selected.isEmpty, 'clear');
              final marker = m.items.first;
              marker.onClick!(marker);
              await tester.pump();
              check(m.selected.contains(0), 'open');
              if (n == 3) {
                marker.onClick!(marker);
                check(m.selected.isEmpty, 'toggle');
              }
            }
          } else if (geometryPages.contains(id)) {
            final g = s.geometry;
            switch (id) {
              case 'polygon-click':
                await tapPoint(
                  const GeoPoint.fromLatLong(36.73030, -120.24512),
                );
                await until(() => s.status.startsWith('Inside'));
                await tapPoint(const GeoPoint.fromLatLong(35, -125));
                await until(() => s.status == 'Outside');
              case 'polygon-hole':
                check(
                  g.polygons.single.holes.length == 2 && s.c.markerCount == 6,
                  'Sapporo rings',
                );
                await tester.pumpAndSettle();
                const insideHole = GeoPoint.fromLatLong(43.065, 141.36);
                check(
                  !s.c.dispatchOverlayTap(insideHole),
                  'hole consumed by polygon',
                );
                await tapPoint(insideHole);
                check(s.status.startsWith('Map ·'), 'hole tap ${s.status}');
              case 'polyline-click':
                await tapPoint(
                  const GeoPoint.fromLatLong(35.548852, 139.784086),
                );
                await until(() => g.drops.isNotEmpty);
              case 'polygon-geodesic':
                check(
                  g.polygons.length == 2 &&
                      g.polygons.last.geodesic &&
                      !g.polygons.first.geodesic,
                  'triangle comparison',
                );
              case 'polyline':
                check(
                  g.lines.single.points.length == 6 && s.c.markerCount == 6,
                  'waypoints',
                );
              case 'polygon' || 'circle':
                if (id == 'polygon')
                  check(
                    g.polygons.single.points.length == 12,
                    'Hakodate vertices',
                  );
                if (id == 'circle')
                  check(g.circle!.radiusMeters > 4900000, 'circle radius');
                await tester.drag(
                  find.byKey(const ValueKey('opacity')),
                  const Offset(55, 0),
                );
                await tester.pump();
                check(g.opacity != .3, 'opacity slider');
              case 'polygons':
                check(g.polygons.length == 30, 'initial grid');
                await tester.tap(find.text('+'));
                await tester.pump();
                check(g.polygons.length == 40, 'add row');
              case 'rectangle':
                check(g.rectangles.length == 101, 'cell count');
                await tapPoint(const GeoPoint.fromLatLong(35.6709, 139.7744));
                check(
                  s.status == 'cell cell-0-0 on',
                  'cell click: ${s.status}',
                );
            }
          } else if (id == 'map-flyTo') {
            check(s.c.markerCount == 5, 'city icons');
            await tester.tap(find.text('Sydney'));
            await until(
              () =>
                  (s.state.cameraPosition.position.latitude + 33.9506).abs() <
                  .01,
            );
          } else if (id == 'map-fitBounds') {
            final m = s.c.markerEntity('fitbounds_marker')!.state;
            m.position = sw;
            m.onDragStart!(m);
            m.position = ne;
            m.onDrag!(m);
            m.onDragEnd!(m);
          } else if (id == 'tilt-map') {
            check(s.c.markerCount == 41, 'tilt rings');
            await tester.drag(
              find.byKey(const ValueKey('tilt')),
              const Offset(72, 0),
            );
            await until(() => s.tilt > 0);
          } else if (id == 'camera-restriction') {
            await tester.tap(find.text('Zoom > max'));
            await until(
              () =>
                  s.state.cameraPosition.zoom > 15.9 &&
                  s.state.cameraPosition.zoom < 16.1,
            );
          } else if (id == 'map-design') {
            final (from, to) = google
                ? ('Normal', 'Satellite')
                : ('OsmBright', 'OsmBrightEn');
            await tester.tap(find.text(from));
            await tester.pumpAndSettle();
            await tester.tap(find.text(to).last);
            await tester.pumpAndSettle();
            check(s.status == to, 'design selection');
          } else if (id == 'map-projected' || id == 'map-visibleregion') {
            if (id == 'map-projected') {
              await tapPoint(const GeoPoint.fromLatLong(35.681, 139.767));
              await until(() => s.c.markerCount == 2);
              check(
                s
                    .projectionLines('Tapped', s.tappedPoint)
                    .contains('error 0.000 m'),
                'round trip',
              );
            }
            check(
              s.status.contains(id == 'map-projected' ? 'EPSG:3857' : 'SW '),
              'coordinates',
            );
          } else {
            await tester.tap(find.byKey(const ValueKey('action')));
            await tester.pump();
            await until(() => !s.busy, live ? 600 : 150);
            check(s.variant == 1, 'action failed');
          }
          await tester.pump(const Duration(milliseconds: 350));
          if (id == 'raster-header')
            await until(() => s.status.contains('$provider-1'));
          if (id == 'pmtiles' && !google) {
            var imagery = false;
            for (int i = 0; i < 100 && !imagery; i++) {
              imagery = (await layerIds(tester, s.map)).contains('imagery');
              if (!imagery)
                await tester.pump(const Duration(milliseconds: 100));
            }
            check(imagery, 'missing imagery');
          }
          if (id == 'pmtiles')
            await until(() => (s.archives?.hits['whitney'] ?? 0) > 0);
          if (id == 'antenna-horizons')
            await until(() => s.state.cameraPosition.position.latitude > 63);
          if (id == 'map-fitBounds') {
            await tester.pump(const Duration(milliseconds: 600));
            final size = s.c.viewSize!;
            for (final p in [sw, ne]) {
              final q = await s.c.screenOffset(p);
              check(
                q.dx >= -1 &&
                    q.dy >= -1 &&
                    q.dx <= size.width + 1 &&
                    q.dy <= size.height + 1,
                'bounds: ${q.dx},${q.dy} / ${size.width},${size.height}',
              );
            }
            check(s.state.cameraPosition.zoom > 10, 'fit zoom');
          }
          if (id == 'ui-settings')
            check(!s.state.uiSettings.scrollGesture, 'gesture');
          if (s.error != null) throw StateError(s.error!);
          record(id, 'PASS $id ${s.status}');
        }
      } catch (e, st) {
        failures.add('$id $e\n${st.toString().split('\n').take(6).join('\n')}');
        results[id] = 'FAIL $id $e';
        debugPrint('FAIL $id $e\n$st');
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 180));
    }
    expect(failures, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 15)));
}

/// The style's layer ids. Pages that swap the style (pmtiles, offline-map)
/// may be mid-reload here: maplibre_gl's web implementation then refuses with
/// STYLE_NOT_READY where Android answers at once, so wait for the new style.
Future<List> layerIds(WidgetTester tester, dynamic map) async {
  for (int i = 0; ; i++) {
    try {
      return await map.getLayerIds() as List;
    } on PlatformException catch (e) {
      if (e.code != 'STYLE_NOT_READY' || i >= 100) rethrow;
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

/// The Google map objects the plugin was handed, as `kind:id` (tile overlays
/// as `tile:<layer id>#<n>`), after the pending changes went out.
Future<List<String>> googleIds(WidgetTester tester, Object controller) async {
  final map = (controller as GoogleMapViewController).holder.map;
  await tester.pump(const Duration(milliseconds: 50));
  await Future.wait([
    map.markers.flush(),
    map.polygons.flush(),
    map.polylines.flush(),
    map.groundOverlays.flush(),
  ]);
  return map.debugIds();
}

/// Taps [marker] the way its provider reports it: MapLibre draws markers as
/// features the tap cascade hit-tests; a native Google marker reports its own
/// tap event.
Future<void> tapMarker(
  BaseMapViewController c,
  MarkerEntityInterface<Object?> marker,
) async {
  if (c is GoogleMapViewController) {
    c.onMarkerClick(MarkerId(marker.state.id));
  } else {
    await c.tapAt(GeoPoint.from(marker.state.position));
  }
}

Future<void> testStores(WidgetTester tester, bool live) async {
  await tester.pumpWidget(MaterialApp(home: StoreMapPage(local: !live)));
  final s = tester.state<StoreMapComponentState>(
    find.byType(StoreMapComponent),
  );
  for (int i = 0; i < 250 && !s.ready && s.error == null; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(s.error, isNull);
  expect(s.ready, isTrue);
  final c = s.controller!;
  final camera = await c.syncCameraNow();
  expect(camera!.position.latitude, closeTo(21.382314, .0001));
  expect(camera.position.longitude, closeTo(-157.933097, .0001));
  expect(camera.zoom, closeTo(10, .01));
  final markers = s.model.markerList;
  expect(markers.length, 25);
  expect(markers.every((m) => m.draggable && c.hasMarker(m)), isTrue);
  expect(markers.map((m) => m.icon).toSet().length, 4);
  final marker = markers[1];
  final pt = await c.screenOffset(marker.position);
  final pixel = math.Point(pt.dx, pt.dy - 20);
  await tester.pump(const Duration(milliseconds: 400));
  if (google) {
    final ids = await googleIds(tester, c);
    expect(ids.where((id) => id.startsWith('marker:')).length, 25);
    // A native Google marker's tap is the SDK's marker tap event.
    expect(
      (c as GoogleMapViewController).onMarkerClick(MarkerId(marker.id)),
      isTrue,
    );
  } else {
    final map = (c as MapLibreViewController).map;
    expect(
      await map.queryRenderedFeatures(pixel, ['markers-layer'], null),
      isNotEmpty,
    );
    await c.tapPixel(pixel);
  }
  for (int i = 0; i < 20 && find.byType(InfoBubble).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.text('Get Directions'), findsOneWidget);
  final selected = s.model.selectedMarker.value!;
  // The SDK places the bubble: its tail on the icon's infoAnchor, as drawn.
  final anchor = await c.screenOffset(selected.position);
  await tester.pump();
  final bubble = tester.getRect(find.byType(InfoBubble));
  final origin = tester.getTopLeft(find.byType(StoreMapComponent));
  final icon = selected.icon!;
  final bitmap = icon.toBitmapIcon();
  expect(bubble.bottomCenter.dx - origin.dx, closeTo(anchor.dx, .5));
  expect(
    bubble.bottomCenter.dy - origin.dy,
    closeTo(
      anchor.dy + (icon.infoAnchor.dy - bitmap.anchor.dy) * bitmap.size.height,
      .5,
    ),
  );
  expect(find.text((selected.extra as StoreInfo).address), findsOneWidget);
  final ocean = const math.Point(55.0, 465.0);
  await c.tapPixel(ocean);
  await tester.pump();
  await bubbleWithin(tester, shown: false, why: 'store bubble closes');
  expect(find.text('Get Directions'), findsNothing);
  await tester.tap(find.byTooltip('Open menu'));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
  expect(find.text('MapConductor Demo'), findsOneWidget);
}

/// The clustering page on flatter-marker-clustering: 24,526 post offices
/// clustered by MarkerClusterGroup, expanding on zoom, cluster taps zooming
/// in, singles opening their bubble and the debug hulls toggling.
Future<String> testPostOfficeCluster(WidgetTester tester, bool live) async {
  final key = GlobalKey<MarkerClusterMapPageState>();
  await tester.pumpWidget(
    MaterialApp(
      home: MarkerClusterMapPage(key: key, local: !live),
    ),
  );
  final page = key.currentState!;
  final model = page.model;
  Future<void> until(
    bool Function() condition,
    String why, [
    int ticks = 300,
  ]) async {
    for (var i = 0; i < ticks && !condition(); i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final error = page.component?.error;
    if (error != null) throw StateError('$error');
    if (!condition()) throw StateError('timeout: $why');
  }

  await until(
    () => model.markerList.value.length == 24526 && !model.isDataLoading.value,
    'post offices',
  );
  final c = page.component!.controller!;
  StrategyMarkerController<Object?> group() => c
      .overlayControllersOf(OverlayKind.Marker)
      .whereType<StrategyMarkerController<Object?>>()
      .single;
  List<MarkerEntityInterface<Object?>> rendered(String prefix) => group()
      .markerManager
      .allEntities()
      .where((e) => e.isRendered && e.state.id.startsWith(prefix))
      .toList();
  int zoomOf(String clusterId) => int.parse(clusterId.split('_')[1]);

  await until(
    () =>
        rendered('cluster_').length > 3 &&
        rendered('cluster_').every((e) => zoomOf(e.state.id) == 10),
    'clusters at zoom 10',
  );
  final atTen = rendered('cluster_');
  final counts = [
    for (final e in atTen) (e.state.extra! as MarkerCluster).count,
  ];
  if (counts.any((n) => n < 3)) throw StateError('minClusterSize: $counts');
  // Far fewer markers than post offices on screen: clustering happened.
  final drawnAtTen = group().markerManager.allEntities().length;
  if (drawnAtTen > 2000) throw StateError('not clustered: $drawnAtTen');

  if (google) {
    // The group's clusters are native Google markers.
    final ids = await googleIds(tester, c);
    if (!ids.any((id) => id.startsWith('marker:cluster_'))) {
      throw StateError('no cluster markers: ${ids.length}');
    }
  } else {
    // The group draws through its own layer, and MapLibre renders it.
    final map = (c as MapLibreViewController).map;
    final ids = (await map.getLayerIds()).whereType<String>();
    final layer = ids.firstWhere(
      (id) => id.startsWith('markers-layer-'),
      orElse: () => throw StateError('no group layer: $ids'),
    );
    final size = c.viewSize!;
    var features = <dynamic>[];
    for (var i = 0; i < 50 && features.isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      features = await map.queryRenderedFeaturesInRect(
        Rect.fromLTWH(0, 0, size.width, size.height),
        [layer],
        null,
      );
    }
    if (!features.any((f) => '${f['id']}'.startsWith('marker-cluster_'))) {
      throw StateError('no rendered cluster features: ${features.length}');
    }
  }

  // A cluster tap zooms in on its members (onClusterClick).
  final center = c.viewSize!.center(Offset.zero);
  Future<double> distanceToCenter(MarkerEntityInterface<Object?> e) async =>
      ((await c.screenOffset(e.state.position)) - center).distance;
  var target = atTen.first;
  var best = double.infinity;
  for (final e in atTen) {
    final d = await distanceToCenter(e);
    if (d < best) {
      best = d;
      target = e;
    }
  }
  await tapMarker(c, target);
  final state = model.mapViewState!;
  await until(() => state.cameraPosition.zoom > 11.9, 'cluster tap zoom');

  // Expanding on zoom: the clusters are rebuilt for the new zoom and split.
  await until(
    () =>
        rendered('cluster_').isNotEmpty &&
        rendered('cluster_').every((e) => zoomOf(e.state.id) == 12),
    'clusters at zoom 12',
  );
  state.moveCameraTo(
    MapCameraPosition(
      position: const GeoPoint.fromLatLong(35.681236, 139.767125),
      zoom: 16,
    ),
  );
  await until(
    () => rendered('postoffice-').length >= 3,
    'single post offices at zoom 16',
  );
  final singles = rendered('postoffice-').length;

  // A single opens its bubble.
  final single = rendered('postoffice-').first;
  await tapMarker(c, single);
  await until(
    () => find.byType(InfoBubble).evaluate().isNotEmpty,
    'post office bubble',
    40,
  );
  final office = single.state.extra! as PostOffice;
  if (find.text(office.name).evaluate().isEmpty) {
    throw StateError('bubble text ${office.name}');
  }

  // Debug hulls: back to zoom 10, switch on, hull polygons appear.
  state.moveCameraTo(MarkerClusterMapPageViewModel.initCameraPosition);
  await until(
    () =>
        rendered('cluster_').length > 3 &&
        rendered('cluster_').every((e) => zoomOf(e.state.id) == 10),
    'clusters at zoom 10 again',
  );
  await tester.tap(find.byType(Switch));
  await tester.pump();
  bool hulls() => rendered(
    'cluster_',
  ).any((e) => c.hasOverlay(OverlayKind.Polygon, 'cluster-hull-${e.state.id}'));
  await until(hulls, 'debug hulls');
  await tester.tap(find.byType(Switch));
  await tester.pump();
  await until(() => !hulls(), 'debug hulls off');
  return '${atTen.length} clusters at z10 ($drawnAtTen markers drawn), '
      '$singles singles at z16';
}

/// Waits for a bubble of the map's content to show or go (it follows the
/// next run of `content`), and prints how long that took.
Future<void> bubbleWithin(
  WidgetTester tester, {
  required bool shown,
  required String why,
}) async {
  final watch = Stopwatch()..start();
  bool done() => find.byType(InfoBubble).evaluate().isNotEmpty == shown;
  while (!done() && watch.elapsedMilliseconds < 2000) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  if (!done()) throw StateError(why);
  debugPrint('BUBBLE $why ${watch.elapsedMilliseconds} ms');
}
