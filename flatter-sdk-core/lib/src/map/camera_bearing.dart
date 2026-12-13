abstract final class CameraBearing {
  static double normalizeDegrees360(double degrees) {
    if (!degrees.isFinite) return 0;
    final wrapped = degrees.remainder(360);
    return wrapped < 0 ? wrapped + 360 : wrapped;
  }

  static double toNativeHeading(double bearing) =>
      normalizeDegrees360(-bearing);
  static double bearingFromNativeHeading(double heading) =>
      normalizeDegrees360(-heading);
  static double toNativeRotation(double bearing) =>
      normalizeDegrees360(bearing);
  static double bearingFromNativeRotation(double rotation) =>
      normalizeDegrees360(rotation);
}
