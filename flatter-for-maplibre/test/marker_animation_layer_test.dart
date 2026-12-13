import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:flatter_for_maplibre/flatter_for_maplibre.dart' as mc;
import 'package:flatter_for_maplibre/src/marker/marker_animation_layer.dart';

void main() {
  testWidgets(
    'Drop follows screen coordinates and cancellation suppresses completion',
    (tester) async {
      final layer = MarkerAnimationLayer();
      addTearDown(layer.dispose);
      await tester.pumpWidget(
        fw.Directionality(
          textDirection: fw.TextDirection.ltr,
          child: layer.overlay((_) async => const mc.Offset(100, 200)),
        ),
      );
      final icon = const mc.MapLibreDefaultMarkerIcon().toBitmapIcon();
      final state = mc.MarkerState(
        position: const mc.GeoPoint.fromLatLong(0, 0),
      );
      var finished = 0;
      void start() => layer.start(
        mc.MarkerAnimationOverlayEntry(
          id: state.id,
          state: state,
          icon: icon,
          animation: mc.MarkerAnimation.Drop,
          durationMillis: 300,
          onFinished: () => finished++,
        ),
      );
      start();
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(tester.getTopLeft(find.byType(fw.Image)), const fw.Offset(76, 52));
      await tester.pump(const Duration(milliseconds: 151));
      await tester.pump();
      expect(finished, 1);
      expect(find.byType(fw.Image), findsNothing);
      start();
      await tester.pump();
      layer.cancel(state.id);
      await tester.pumpAndSettle();
      expect(finished, 1);
    },
  );
}
