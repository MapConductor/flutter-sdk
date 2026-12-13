import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flatter_for_maplibre/flatter_for_maplibre.dart' show InfoBubble;

void main() {
  testWidgets('body and centered triangular tail share an unbroken outline', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: InfoBubble(child: SizedBox(width: 100, height: 40)),
        ),
      ),
    );
    final widget = tester.widget<CustomPaint>(find.byType(CustomPaint));
    final pixels = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder)..scale(4);
      widget.painter!.paint(canvas, const Size(116, 64));
      final picture = recorder.endRecording();
      final image = await picture.toImage(464, 256);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      picture.dispose();
      return bytes!;
    });
    int pixel(int x, int y) => pixels!.getUint32((y * 464 + x) * 4);
    expect(pixel(0, 0), 0);
    expect(pixel(2, 100), 0x000000ff);
    expect(pixel(5, 100), 0xffffffff);
    expect(pixel(232, 224), 0xffffffff);
    expect(pixel(232, 239), 0xffffffff);
    expect(pixel(240, 239), 0x000000ff);
    expect(pixel(250, 239), 0);
    expect(pixel(232, 254), 0x000000ff);
  });
  testWidgets(
    'Compose padding and tail hit region preserve map and child taps',
    (tester) async {
      int map = 0, body = 0, child = 0;
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => map++,
              ),
              Center(
                child: InfoBubble(
                  onTap: () => body++,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => child++,
                    child: const SizedBox(width: 100, height: 40),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
      final finder = find.byType(InfoBubble);
      final rect = tester.getRect(finder);
      expect(rect.size, const Size(116, 64));
      await tester.tapAt(rect.topLeft + const Offset(4, 20));
      await tester.tapAt(rect.center);
      await tester.tapAt(rect.bottomCenter - const Offset(0, 4));
      expect([map, body, child], [1, 1, 1]);
    },
  );
  testWidgets(
    'rich and styled bubbles reserve the specified padding plus the tail',
    (tester) async {
      for (final (radius, padding) in [(12.0, 16.0), (6.0, 10.0)]) {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: InfoBubble(
                cornerRadius: radius,
                contentPadding: padding,
                child: const SizedBox(width: 200, height: 60),
              ),
            ),
          ),
        );
        expect(
          tester.getSize(find.byType(InfoBubble)),
          Size(200 + 2 * padding, 68 + 2 * padding),
        );
      }
    },
  );
}
