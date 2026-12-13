import 'dart:async';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'composite contains text outside pin, tiles share separate images',
    () async {
      final icons = await Future.wait([
        for (final pos in ['left', 'right', 'left'])
          DefaultMarkerIcon(
            label: 'ABCD',
            labelPosition: pos,
            pixelRatio: 2,
          ).ready,
      ]);
      final left = icons.first, right = icons[1];
      expect(left.toBitmapIcon(), same(icons.last.toBitmapIcon()));
      expect(left.tileParts().body, same(right.tileParts().body));
      expect(
        left.tileParts().label!.bitmap,
        same(right.tileParts().label!.bitmap),
      );
      for (final icon in [left, right]) {
        final bitmap = icon.toBitmapIcon();
        final png = MarkerTileImage.decodePng(bitmap.bitmap)!;
        final layout = icon.layout;
        expect(png.width, layout.bitmapWidth);
        expect(bitmap.size.width, png.width / 2);
        expect(
          (icon.anchor.dy - icon.infoAnchor.dy) * bitmap.size.height,
          closeTo(48, 1e-6),
        );
        final cx = layout.labelCenterX;
        expect(
          cx,
          icon == left
              ? lessThan(layout.markerOffsetX)
              : greaterThan(icon.size),
        );
        final x = cx.floor();
        expect([
          for (int y = 0; y < png.height; y++)
            png.rgba[4 * (y * png.width + x) + 3],
        ], contains(255));
        expect(
          icon.tileParts().label!.centerOffsetX,
          closeTo((cx - layout.markerOffsetX - icon.size / 2) / 2, 1e-6),
        );
      }
    },
  );
  test('vertical graphemes, scale and notification', () async {
    final icon = DefaultMarkerIcon(
      label: 'A\u0301BC',
      labelWritingMode: 'vertical-rl',
      pixelRatio: 1,
    );
    var loaded = 0;
    icon.whenImageLoaded(() => loaded++);
    await icon.ready;
    expect(loaded, 1);
    final label = icon.tileParts().label!.bitmap;
    expect(label.size.height, 58);
    final large = await DefaultMarkerIcon(
      label: 'A\u0301BC',
      labelWritingMode: 'vertical-rl',
      pixelRatio: 1,
      scale: 2,
    ).ready;
    expect(large.tileParts().label!.bitmap.size.height, label.size.height);
    expect(large.tileParts().body.size.width, 96);
  });

  test(
    'URL image keeps label and anchors when replacing transparent body',
    () async {
      final source = await DefaultMarkerIcon(pixelRatio: 1).ready;
      final uri = Uri.dataFromBytes(
        source.toBitmapIcon().bitmap,
        mimeType: 'image/png',
      );
      final icon = ImageIcon(
        imageUrl: uri.toString(),
        label: 'URL',
        labelPosition: 'bottom',
        pixelRatio: 1,
      );
      final loaded = Completer<void>();
      icon.whenImageLoaded(loaded.complete);
      await icon.ready;
      final initial = icon.tileParts();
      final anchor = icon.anchor;
      await loaded.future.timeout(const Duration(seconds: 5));
      expect(icon.tileParts().label!.bitmap, same(initial.label!.bitmap));
      expect(icon.anchor.dx, anchor.dx);
      expect(icon.anchor.dy, anchor.dy);
      expect(icon.tileParts().body.bitmap, isNot(equals(initial.body.bitmap)));
      expect(icon.tileParts().label!.centerOffsetY, greaterThan(24));
    },
  );
  test('copy preserves requested anchors, allows removing the label', () async {
    final base = DefaultMarkerIcon(
      label: 'ABC',
      labelPosition: 'left',
      pixelRatio: 1,
    );
    final copy = base.copy(scale: 2, label: null);
    await Future.wait([base.ready, copy.ready]);
    expect(base.label, 'ABC');
    expect(copy.label, isNull);
    expect(copy.scale, 2);
    expect(copy.infoAnchor.dx, .5);
    expect(copy.tileParts().label, isNull);
    final img = ImageIcon(
      image: base.toBitmapIcon().bitmap,
      label: 'photo',
      labelPosition: 'bottom',
      pixelRatio: 1,
    );
    final replacement = img.copy(
      asset: null,
      image: copy.toBitmapIcon().bitmap,
      label: null,
    );
    await Future.wait([img.ready, replacement.ready]);
    expect(replacement.anchor.dy, .5);
    expect(replacement.image, same(copy.toBitmapIcon().bitmap));
  });
}
