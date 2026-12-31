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

/// [items] back to front, stacked as markers are ([MarkerDrawOrder.of]): a
/// larger zIndex in front, then the one lower on screen, then the one further
/// left. Items with the same order keep their order in [items].
///
/// InfoBubbles are stacked with this, each as the marker it belongs to (a
/// bubble at a position as a marker with no zIndex there), so the bubble of
/// the marker in front is in front too. All bubbles stay above all markers.
/// js-sdk-core's `sortByMarkerDrawOrder`.
List<T> sortByMarkerDrawOrder<T>(
  Iterable<T> items,
  int? Function(T item) zIndexOf,
  GeoPointInterface Function(T item) positionOf, {
  double headingDegrees = 0,
  double originLongitude = 0,
}) {
  var index = 0;
  final keyed = [
    for (final item in items)
      (
        item: item,
        index: index++,
        order: MarkerDrawOrder.of(zIndexOf(item), positionOf(item),
            headingDegrees: headingDegrees, originLongitude: originLongitude),
      ),
  ];
  // List.sort is not stable: the index breaks ties.
  keyed.sort((a, b) {
    final byOrder = a.order.compareTo(b.order);
    return byOrder != 0 ? byOrder : a.index.compareTo(b.index);
  });
  return [for (final entry in keyed) entry.item];
}
