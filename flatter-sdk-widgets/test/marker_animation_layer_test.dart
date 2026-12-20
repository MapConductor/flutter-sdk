import 'dart:convert';

import 'package:flutter/widgets.dart' as fw;
import 'package:flutter_test/flutter_test.dart';
import 'package:flatter_sdk_widgets/flatter_sdk_widgets.dart' as mc;

void main() {
  testWidgets(
    'Drop follows screen coordinates and cancellation suppresses completion',
    (tester) async {
      final layer = mc.MarkerAnimationStore();
      addTearDown(layer.dispose);
      await tester.pumpWidget(
        fw.Directionality(
          textDirection: fw.TextDirection.ltr,
          child: mc.MarkerAnimationLayer(
            store: layer,
            project: (_) async => const mc.Offset(100, 200),
          ),
        ),
      );
      // A 48 x 48 pin anchored at its bottom centre.
      final icon = mc.BitmapIcon(
        bitmap: _pixel,
        anchor: const mc.Offset(.5, 1),
        size: const mc.Size(48, 48),
      );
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

/// A 1 x 1 transparent PNG.
final _pixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);
