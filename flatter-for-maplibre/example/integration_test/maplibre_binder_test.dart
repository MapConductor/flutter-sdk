import 'dart:async';
import 'dart:math' as math;

import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

/// What MapViewBinder changed for a map view's `content` (MapConductor/parity
/// PLAN.md step 4b): a state written in place reaches the map without a
/// controller call, and a new object with a known id gives its values to the
/// object already on the map.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('content markers follow their state', (tester) async {
    const center = GeoPoint.fromLatLong(35.681236, 139.767125);
    const east = GeoPoint.fromLatLong(35.681236, 139.772125);
    const west = GeoPoint.fromLatLong(35.681236, 139.762125);
    const style =
        '{"version":8,"sources":{},"layers":[{"id":"base","type":"background","paint":{"background-color":"#e7edf4"}}]}';
    final errors = <Object>[];
    final ready = Completer<MapLibreViewController>();
    final state = MapLibreViewState(
      mapDesignType: MapLibreDesign(id: 'test', styleJsonURL: style),
      initialCameraPosition: MapCameraPosition(position: center, zoom: 14),
    );
    final written = MarkerState(id: 'written', position: center);
    var rebuiltAt = west;

    Widget view() => MaterialApp(
      home: Scaffold(
        body: MapLibreMapView(
          state: state,
          content: (scope) => scope
            ..marker(written)
            // A new object every build, as a widget's build makes them.
            ..markers([MarkerState(id: 'rebuilt', position: rebuiltAt)]),
          onMapReady: ready.complete,
          onError: (error, _) => errors.add(error),
        ),
      ),
    );

    Future<bool> drawnAt(
      MapLibreViewController controller,
      GeoPoint point,
    ) async {
      final p = await controller.holder.toScreenOffsetAsync(point);
      final pixel = math.Point(p.dx, p.dy - 18);
      for (var i = 0; i < 40; i++) {
        final features = await controller.map.queryRenderedFeatures(pixel, [
          'markers-layer',
        ], null);
        if (features.isNotEmpty) return true;
        await tester.pump(const Duration(milliseconds: 50));
      }
      return false;
    }

    await tester.pumpWidget(view());
    for (var i = 0; i < 100 && !ready.isCompleted && errors.isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final controller = await ready.future.timeout(const Duration(seconds: 30));
    expect(await drawnAt(controller, center), isTrue);
    expect(await drawnAt(controller, west), isTrue);
    final firstRebuilt = controller.markers.getEntity('rebuilt')!.state;

    // Written in place: no rebuild, no controller call.
    written.position = east;
    expect(await drawnAt(controller, east), isTrue);
    expect(await drawnAt(controller, center), isFalse);

    // A rebuild hands a new object with the same id: the first one stays
    // and takes its values.
    rebuiltAt = center;
    await tester.pumpWidget(view());
    expect(await drawnAt(controller, center), isTrue);
    expect(await drawnAt(controller, west), isFalse);
    expect(controller.markers.getEntity('rebuilt')!.state, same(firstRebuilt));
    expect(firstRebuilt.position, center);

    expect(errors, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 2)));

  testWidgets('a content bubble stays on its marker', (tester) async {
    const center = GeoPoint.fromLatLong(35.681236, 139.767125);
    const east = GeoPoint.fromLatLong(35.681236, 139.772125);
    const style =
        '{"version":8,"sources":{},"layers":[{"id":"base","type":"background","paint":{"background-color":"#e7edf4"}}]}';
    final errors = <Object>[];
    final ready = Completer<MapLibreViewController>();
    final state = MapLibreViewState(
      mapDesignType: MapLibreDesign(id: 'test', styleJsonURL: style),
      initialCameraPosition: MapCameraPosition(position: center, zoom: 14),
    );
    final marker = MarkerState(id: 'pin', position: center);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MapLibreMapView(
            state: state,
            content: (scope) => scope
              ..marker(marker)
              ..infoBubble(marker: marker, child: const Text('here')),
            onMapReady: ready.complete,
            onError: (error, _) => errors.add(error),
          ),
        ),
      ),
    );
    for (var i = 0; i < 100 && !ready.isCompleted && errors.isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final controller = await ready.future.timeout(const Duration(seconds: 30));

    // The tail on the default pin's top (48 logical pixels above the point).
    Future<void> tailAt(GeoPoint point) async {
      final origin = tester.getTopLeft(find.byType(MapLibreMapView));
      final p = await controller.holder.toScreenOffsetAsync(point);
      final expected = Offset(origin.dx + p.dx, origin.dy + p.dy - 48);
      Offset tail() => tester.getRect(find.byType(InfoBubble)).bottomCenter;
      for (var i = 0; i < 40; i++) {
        if (find.byType(InfoBubble).evaluate().isNotEmpty &&
            (tail() - expected).distance < 1) {
          return;
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(find.byType(InfoBubble), findsOneWidget);
      expect(tail().dx, closeTo(expected.dx, 1));
      expect(tail().dy, closeTo(expected.dy, 1));
    }

    await tailAt(center);
    // Written in place: the bubble follows without a rebuild.
    marker.position = east;
    await tailAt(east);
    // The camera moves: the bubble stays on the marker.
    state.moveCameraTo(
      MapCameraPosition(position: east, zoom: 15),
      durationMillis: 0,
    );
    await tailAt(east);
    expect(errors, isEmpty);
  }, timeout: const Timeout(Duration(minutes: 2)));
}
