import 'dart:math' as math;

import '../projection/earth.dart';
import 'spherical.dart' show toRadians;

double calculateMetersPerPixel({
  required double latitude,
  required double zoom,
  double tileSize = 256,
}) =>
    Earth.CIRCUMFERENCE_METERS /
    tileSize /
    math.pow(2, zoom) *
    math.cos(toRadians(latitude.abs()));
