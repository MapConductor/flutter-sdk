import 'dart:math' as math;

abstract final class Earth {
  static const RADIUS_METERS = 6378137.0;
  static const CIRCUMFERENCE_METERS = 2 * math.pi * RADIUS_METERS;
  static const FLATTENING = 1.0 / 298.257223563;
  static const SEMI_MINOR_AXIS_METERS = RADIUS_METERS * (1 - FLATTENING);
  static const ECCENTRICITY_SQUARED = FLATTENING * (2 - FLATTENING);
}
