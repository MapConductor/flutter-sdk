import 'dart:math' as math;

import '../features/geo_point.dart';
import '../polygon/polygon_tile_geometry.dart' show mercatorY;

class MarkerDrawOrderFrame {
  const MarkerDrawOrderFrame(
      {this.headingDegrees = 0, this.originLongitude = 0});
  static const NorthUp = MarkerDrawOrderFrame();
  final double headingDegrees;
  final double originLongitude;

  bool differsEnoughFrom(MarkerDrawOrderFrame other) =>
      _angleBetween(headingDegrees, other.headingDegrees) >= 0.5 ||
      _angleBetween(originLongitude, other.originLongitude) >= 90;

  static double _angleBetween(double a, double b) {
    final distance = (a - b) % 360;
    return math.min(distance, 360 - distance);
  }
}

abstract final class MarkerDrawOrder {
  static const _tiebreakSpan = 0.45;
  static const _leftWeight = 1e-9;
  static const INT_STRIDE = 1000000;
  static const MAX_INT_Z_INDEX = 2146;

  static double of(
    int? zIndex,
    GeoPointInterface position, {
    double headingDegrees = 0,
    double originLongitude = 0,
    MarkerDrawOrderFrame? frame,
  }) =>
      (zIndex ?? 0) +
      _tiebreak(position, frame?.headingDegrees ?? headingDegrees,
          frame?.originLongitude ?? originLongitude);

  static int ofInt(
    int? zIndex,
    GeoPointInterface position, {
    double headingDegrees = 0,
    double originLongitude = 0,
    MarkerDrawOrderFrame? frame,
  }) {
    final primary = (zIndex ?? 0).clamp(-MAX_INT_Z_INDEX, MAX_INT_Z_INDEX);
    final value = _tiebreak(position, frame?.headingDegrees ?? headingDegrees,
        frame?.originLongitude ?? originLongitude);
    return primary * INT_STRIDE +
        (value / _tiebreakSpan * (INT_STRIDE - 1)).truncate();
  }

  static double _tiebreak(GeoPointInterface position, double headingDegrees,
      double originLongitude) {
    var dx =
        (position.longitude + 180) / 360 - (originLongitude + 180) / 360;
    dx -= (dx + 0.5).floorToDouble();
    final dy = mercatorY(position.latitude) - 0.5;
    final angle = headingDegrees * math.pi / 180;
    final down = -dx * math.sin(angle) + dy * math.cos(angle);
    final right = dx * math.cos(angle) + dy * math.sin(angle);
    final down01 = (0.5 + down / math.sqrt2).clamp(0.0, 1.0);
    final left01 = (0.5 - right / math.sqrt2).clamp(0.0, 1.0);
    return math.min(
        _tiebreakSpan * (down01 * (1 - _leftWeight) + left01 * _leftWeight),
        _tiebreakSpan * (1 - 1e-12));
  }
}
