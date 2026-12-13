class IconResource {
  const IconResource(
      {required this.name,
      required this.width,
      required this.height,
      required this.anchorX,
      required this.anchorY,
      required this.resourceId});
  final String name;
  final double width, height, anchorX, anchorY;
  final int resourceId;
}

/// Device metrics supplied by the host. Defaults match Android's JVM tests.
class DisplayMetrics {
  const DisplayMetrics(
      {this.density = 1,
      this.fontScale = 1,
      this.widthPixels = 1080,
      this.heightPixels = 1920,
      this.scaleText});
  final double density, fontScale;
  final int widthPixels, heightPixels;
  final double Function(double)? scaleText;
  double get scaledDensity => density * fontScale;
  int get densityDpi => (density * 160).round();
}

abstract final class ResourceProvider {
  static DisplayMetrics _metrics = const DisplayMetrics();
  static double? _bitmapDensityOverride;
  static void init(DisplayMetrics metrics) {
    _metrics = metrics;
  }

  static DisplayMetrics getDisplayMetrics() => _metrics;
  static double getDensity() => _metrics.density;
  static void setBitmapDensity(double? density) {
    _bitmapDensityOverride = density;
  }

  static double getBitmapDensity() => _bitmapDensityOverride ?? getDensity();
  static double dpToPx(num dp) => dp * getDensity();
  // The metadata override does not change the pixel dimensions.
  static double dpToPxForBitmap(num dp) => dpToPx(dp);
  static double getFontScale() => _metrics.fontScale;
  static double getEffectiveScaledDensity() => _metrics.scaledDensity;
  static double pxToSp(double px) => px / getEffectiveScaledDensity();
  static double spToPx(num sp) =>
      dpToPx(_metrics.scaleText?.call(sp.toDouble()) ?? sp * getFontScale());
  static int getOptimalTileSize() => getDensity() >= 2 ? 512 : 256;
}
