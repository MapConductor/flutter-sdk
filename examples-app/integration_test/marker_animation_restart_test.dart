import 'dart:async';

import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

/// A marker's native pin is hidden while its overlay animation runs and drawn
/// again when its last animation ends: after a single run, after a new
/// animation replaced a running one, and after the state changed during a run
/// (android-sdk-core's MarkerAnimationVisibilityTest, on a device).
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const center = GeoPoint.fromLatLong(35.681236, 139.767125);
  const style =
      '{"version":8,"sources":{},"layers":[{"id":"base","type":"background","paint":{"background-color":"#e7edf4"}}]}';

  Future<List<String>> run(
    WidgetTester tester,
    String name,
    Future<void> Function(
      MarkerState marker,
      Future<void> Function(int ms) pass,
      Future<void> Function(String label) probe,
    )
    script,
  ) async {
    final errors = <Object>[];
    final ready = Completer<MapLibreViewController>();
    final state = MapLibreViewState(
      mapDesignType: MapLibreDesign(id: 'test-$name', styleJsonURL: style),
      initialCameraPosition: MapCameraPosition(position: center, zoom: 14),
    );
    final marker = MarkerState(id: 'm', position: center);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MapLibreMapView(
            state: state,
            content: (scope) => scope.marker(marker),
            onMapReady: ready.complete,
            onError: (error, _) => errors.add(error),
          ),
        ),
      ),
    );
    for (var i = 0; i < 300 && !ready.isCompleted; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final controller = await ready.future;

    // Real time and frames together (the overlay animates on frames).
    Future<void> pass(int ms) async {
      final clock = Stopwatch()..start();
      while (clock.elapsedMilliseconds < ms) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    Future<int> drawn() async {
      final size = tester.getSize(find.byType(MapLibreMapView));
      final features = await controller.map.queryRenderedFeaturesInRect(
        Offset.zero & size,
        ['markers-layer'],
        null,
      );
      return features.length;
    }

    for (var i = 0; i < 100 && await drawn() == 0; i++) {
      await pass(50);
    }
    expect(await drawn(), 1);

    final log = <String>[];
    await script(marker, pass, (label) async {
      await pass(100); // let the pin's source reach the map
      log.add(
        '$label=${await drawn()}/${controller.markers.getEntity('m')?.visible}',
      );
    });
    expect(errors, isEmpty);
    debugPrint('AnimRestart $name $log');
    return log;
  }

  testWidgets('single run', (tester) async {
    final log = await run(tester, 'single', (m, pass, probe) async {
      m.animate(MarkerAnimation.Bounce);
      await pass(500);
      await probe('during');
      await pass(2000);
      await probe('after');
    });
    expect(log, ['during=0/false', 'after=1/true']);
  });

  testWidgets('a new animation during one', (tester) async {
    final log = await run(tester, 'restartDrop', (m, pass, probe) async {
      m.animate(MarkerAnimation.Bounce);
      await pass(150);
      m.animate(MarkerAnimation.Drop);
      await pass(100);
      await probe('during2nd');
      await pass(1500);
      await probe('after');
    });
    expect(log, ['during2nd=0/false', 'after=1/true']);
  });

  testWidgets('a move during an animation', (tester) async {
    final log = await run(tester, 'move', (m, pass, probe) async {
      m.animate(MarkerAnimation.Bounce);
      await pass(300);
      m.position = const GeoPoint.fromLatLong(35.682, 139.768);
      await pass(200);
      await probe('duringAfterMove');
      await pass(2500);
      await probe('after');
    });
    expect(log, ['duringAfterMove=0/false', 'after=1/true']);
  });
}
