import 'dart:async';

import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';
import 'package:flatter_marker_clustering/flatter_marker_clustering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

/// A `markers(...)` inside a MarkerClusterGroup ends its add progress: the
/// group's StrategyMarkerController reports the states the strategy took,
/// those a cluster swallows too (android's and js's cluster groups the same).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('markers in a cluster group report their add progress', (
    tester,
  ) async {
    const center = GeoPoint.fromLatLong(35.681236, 139.767125);
    const style =
        '{"version":8,"sources":{},"layers":[{"id":"base","type":"background","paint":{"background-color":"#e7edf4"}}]}';
    final errors = <Object>[];
    final ready = Completer<MapLibreViewController>();
    final state = MapLibreViewState(
      mapDesignType: MapLibreDesign(id: 'test', styleJsonURL: style),
      initialCameraPosition: MapCameraPosition(position: center, zoom: 11),
    );
    final calls = <String>[];
    final added = <String>{};
    var count = 400;

    // New objects on every build, as a widget's build makes them; most of
    // them end up in clusters at this zoom.
    List<MarkerState> markers() => [
      for (var i = 0; i < count; i++)
        MarkerState(
          id: 'm$i',
          position: GeoPoint.fromLatLong(
            center.latitude + (i ~/ 20 - 10) * 0.002,
            center.longitude + (i % 20 - 10) * 0.002,
          ),
          onAdded: (s) => added.add(s.id),
        ),
    ];

    Widget view() => MaterialApp(
      home: Scaffold(
        body: MapLibreMapView(
          state: state,
          content: (scope) => scope.markerClusterGroup(
            content: (group) => group.markers(
              markers(),
              onAddStart: (total) => calls.add('start $total'),
              onAddEnd: (total) => calls.add('end $total'),
            ),
          ),
          onMapReady: ready.complete,
          onError: (error, _) => errors.add(error),
        ),
      ),
    );

    Future<void> until(bool Function() done) async {
      for (var i = 0; i < 300 && !done(); i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await tester.pumpWidget(view());
    await until(() => ready.isCompleted);
    expect(ready.isCompleted, isTrue);
    await until(() => calls.contains('end 400'));
    expect(calls, ['start 400', 'end 400']);
    expect(added.length, 400);

    // A rebuild with new objects of the same ids: the group hands them over
    // again (and draws again), with nothing new in them.
    await tester.pumpWidget(view());
    await until(() => calls.contains('end 0'));
    expect(calls, ['start 400', 'end 400', 'start 0', 'end 0']);
    expect(added.length, 400);

    // More markers: only the new ones count.
    count = 450;
    await tester.pumpWidget(view());
    await until(() => calls.contains('end 50'));
    expect(calls.skip(4), ['start 50', 'end 50']);
    expect(added.length, 450);
    expect(errors, isEmpty);
  });
}
