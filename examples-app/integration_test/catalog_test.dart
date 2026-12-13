import 'dart:math' as math;

import 'package:flatter_for_maplibre/flatter_for_maplibre.dart'
    show mapLibreLatLng, GeoPoint, InfoBubble, DefaultMarkerIcon;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mapconductor_examples/catalog.dart';
import 'package:mapconductor_examples/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const live = bool.fromEnvironment('LIVE');
  const selection = String.fromEnvironment('ONLY');
  testWidgets('MapLibre catalog', (tester) async {
    final failures = <String>[];
    for (final id in catalog.keys) {
      if (selection.isNotEmpty && !selection.split(',').contains(id)) continue;
      debugPrint('BEGIN $id');
      final key = GlobalKey<DemoState>();
      try {
        if (id == 'map-basic') {
          await testStores(tester, live);
          debugPrint(
            'PASS map-basic Hawaii · 25 stores · selection and dismissal',
          );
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

          final ids = await s.map.getLayerIds();
          Future<void> tapPoint(GeoPoint point) async {
            final pt = await s.c.holder.toScreenOffsetAsync(point);
            await s.c.tap(math.Point(pt.dx, pt.dy), mapLibreLatLng(point));
            await tester.pump(const Duration(milliseconds: 250));
          }

          if (id == 'geojson-basic') check(s.count == 1, 'Dubai polygon');
          if (id == 'kml-layer') check(s.count == 5, 'KML');
          if (id == 'pmtiles') {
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
            await until(() => s.antennas!.drawn > 0);
            await tester.tap(find.byIcon(Icons.filter_list));
            await tester.pump(const Duration(milliseconds: 400));
            await tester.pump(const Duration(milliseconds: 400));
            await tester.tap(find.byKey(const ValueKey('carrier-0')));
            await tester.pump(const Duration(milliseconds: 500));
            await until(() => !s.busy && s.count == 524231);
            await until(() => s.antennas!.drawn > 0);
          }
          if (s.bulk && id != 'gbif-japan')
            check(
              s.count > 0 &&
                  s.layerIds.isNotEmpty &&
                  s.layerIds.every(ids.contains),
              'empty data: ${s.status} $ids',
            );
          if (s.bubble) check(s.anchors.isNotEmpty, 'no anchors');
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
          if (id == 'raster-header')
            await until(() => s.status.contains('maplibre-0'));
          if (id == 'pmtiles')
            check(ids.contains('earth'), 'no Earth layer $ids');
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
            check(s.c.markers.getEntity('overlap-marker') != null, 'overlap');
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
            if (id == 'marker-postoffice-cluster') {
              check(
                ids.contains('groups') && ids.contains('offices'),
                'cluster groups',
              );
              await tester.tap(find.byType(Switch));
              await tester.pumpAndSettle();
              check(s.alternate, 'debug enabled');
              await s.debugClusters();
              await tester.tap(find.byType(Switch));
              await tester.pumpAndSettle();
            }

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
            check(s.c.markers.allEntities().length == 2, 'selection handles');
            await tester.tap(find.text('Download'));
            await tester.pump();
            await until(
              () => !s.busy && !s.selecting && s.package.length > 0,
              1200,
            );
            await tester.pumpAndSettle();
            await tester.tap(find.text('✈ Airplane mode'));
            await until(() => s.offline && s.package.hits > 0);
            check(s.package.length >= 15, 'zoom range');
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
            check(
              m.items.length == n && s.c.markers.allEntities().length == n,
              'marker count',
            );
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
              final pt = await s.c.holder.toScreenOffsetAsync(marker.position);
              final pixel = math.Point<double>(
                pt.dx + label.centerOffsetX,
                pt.dy + label.centerOffsetY,
              );
              check(label.centerOffsetY < -icon.iconSize, 'label above pin');
              check(find.text('信州大学').evaluate().isEmpty, 'no widget overlay');
              await s.c.tap(pixel, await s.map.toLatLng(pixel));
              await tester.pump();
              check(m.selected.contains(1), 'tap bitmap label');
              check(
                find.byType(InfoBubble).evaluate().isNotEmpty,
                'label bubble',
              );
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
                  g.polygons.single.holes.length == 2 &&
                      s.c.markers.allEntities().length == 6,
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
                  g.lines.single.points.length == 6 &&
                      s.c.markers.allEntities().length == 6,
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
            check(s.c.markers.allEntities().length == 5, 'city icons');
            await tester.tap(find.text('Sydney'));
            await until(
              () =>
                  (s.state.cameraPosition.position.latitude + 33.9506).abs() <
                  .01,
            );
          } else if (id == 'map-fitBounds') {
            final m = s.c.markers.getEntity('fitbounds_marker')!.state;
            m.position = sw;
            m.onDragStart!(m);
            m.position = ne;
            m.onDrag!(m);
            m.onDragEnd!(m);
          } else if (id == 'tilt-map') {
            check(s.c.markers.allEntities().length == 41, 'tilt rings');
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
            await tester.tap(find.text('OsmBright'));
            await tester.pumpAndSettle();
            await tester.tap(find.text('OsmBrightEn').last);
            await tester.pumpAndSettle();
            check(s.status == 'OsmBrightEn', 'design selection');
          } else if (id == 'map-projected' || id == 'map-visibleregion') {
            if (id == 'map-projected') {
              await tapPoint(const GeoPoint.fromLatLong(35.681, 139.767));
              await until(() => s.c.markers.allEntities().length == 2);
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
            await until(() => s.status.contains('maplibre-1'));
          if (id == 'pmtiles')
            check(
              (await s.map.getLayerIds()).contains('imagery'),
              'missing imagery',
            );
          if (id == 'pmtiles')
            await until(() => (s.archives?.hits['whitney'] ?? 0) > 0);
          if (id == 'antenna-horizons')
            await until(() => s.state.cameraPosition.position.latitude > 63);
          if (id == 'map-fitBounds') {
            await tester.pump(const Duration(milliseconds: 600));
            final size = s.c.holder.size!;
            for (final p in [sw, ne]) {
              final q = await s.c.holder.toScreenOffsetAsync(p);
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
          debugPrint('PASS $id ${s.status}');
        }
      } catch (e, st) {
        failures.add('$id $e');
        debugPrint('FAIL $id $e\n$st');
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 180));
    }
    expect(failures, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 15)));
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
  final camera = await c.syncCamera();
  expect(camera!.position.latitude, closeTo(21.382314, .0001));
  expect(camera.position.longitude, closeTo(-157.933097, .0001));
  expect(camera.zoom, closeTo(10, .01));
  final markers = s.model.markerList;
  expect(markers.length, 25);
  expect(markers.every((m) => m.draggable && c.hasMarker(m)), isTrue);
  expect(markers.map((m) => m.icon).toSet().length, 4);
  final marker = markers[1];
  final pt = await c.holder.toScreenOffsetAsync(marker.position);
  final pixel = math.Point(pt.dx, pt.dy - 20);
  final at = await c.map.toLatLng(pixel);
  await tester.pump(const Duration(milliseconds: 400));
  expect(
    await c.map.queryRenderedFeatures(pixel, ['markers-layer'], null),
    isNotEmpty,
  );
  await c.tap(pixel, at);
  for (int i = 0; i < 20 && s.anchor == null; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.text('Get Directions'), findsOneWidget);
  final selected = s.model.selectedMarker.value!;
  final bubble = tester.getRect(find.byType(InfoBubble));
  final origin = tester.getTopLeft(find.byType(StoreMapComponent));
  final icon = selected.icon!;
  final bitmap = icon.toBitmapIcon();
  expect(bubble.bottomCenter.dx - origin.dx, closeTo(s.anchor!.dx, .5));
  expect(
    bubble.bottomCenter.dy - origin.dy,
    closeTo(
      s.anchor!.dy + (icon.infoAnchor.dy - bitmap.anchor.dy) * bitmap.size.height,
      .5,
    ),
  );
  expect(find.text((selected.extra as StoreInfo).address), findsOneWidget);
  final ocean = const math.Point(55.0, 465.0);
  await c.tap(ocean, await c.map.toLatLng(ocean));
  await tester.pump();
  expect(find.text('Get Directions'), findsNothing);
  await tester.tap(find.byTooltip('Open menu'));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
  expect(find.text('MapConductor Demo'), findsOneWidget);
}
