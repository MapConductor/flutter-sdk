import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'image scaling preserves the requested anchor and debug frame stays on the body',
    () async {
      const requested = Offset(.25, .75);
      final icon = ImageIcon(
        image: transparentTilePng,
        iconSize: 16,
        pixelRatio: 2,
        anchor: requested,
        debug: true,
        label: 'X',
        labelPosition: 'right',
      );
      await icon.ready;
      final parts = icon.tileParts();
      expect(parts.body.anchor.dx, .25);
      expect(parts.body.anchor.dy, .75);
      expect(parts.body.size.width, 16);
      expect(parts.label, isNotNull);
      final image = MarkerTileImage.decodePng(parts.body.bitmap)!;
      expect((image.width, image.height), (32, 32));
      expect(image.rgba[4 * (16 * 32 + 16) + 3], 0);
      expect(image.rgba[4 * 16 + 3], greaterThan(0));
      final plain = icon.copy(debug: false, label: null);
      await plain.ready;
      expect(
        MarkerTileImage.decodePng(plain.toBitmapIcon().bitmap)!.rgba,
        everyElement(0),
      );
    },
  );
}
