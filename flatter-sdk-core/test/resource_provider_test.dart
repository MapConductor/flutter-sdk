import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    ResourceProvider.init(const DisplayMetrics());
    ResourceProvider.setBitmapDensity(null);
  });
  test('JVM fallback and bitmap density override', () {
    expect(ResourceProvider.getOptimalTileSize(), 256);
    expect(ResourceProvider.dpToPx(10), 10);
    ResourceProvider.init(const DisplayMetrics(density: 2, fontScale: 1.5));
    ResourceProvider.setBitmapDensity(1);
    expect(ResourceProvider.getBitmapDensity(), 1);
    expect(ResourceProvider.dpToPxForBitmap(10), 20);
    expect(ResourceProvider.getOptimalTileSize(), 512);
    expect(ResourceProvider.spToPx(10), 30);
    expect(ResourceProvider.pxToSp(30), 10);
    ResourceProvider.setBitmapDensity(null);
    expect(ResourceProvider.getBitmapDensity(), 2);
  });
  test('host can supply nonlinear text scaling', () {
    ResourceProvider.init(
        DisplayMetrics(density: 3, scaleText: (sp) => sp + 2));
    expect(ResourceProvider.spToPx(10), 36);
  });
}
