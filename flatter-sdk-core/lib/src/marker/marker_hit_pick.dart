import 'dart:math' as math;

import '../features/geo_point.dart';
import '../features/geo_rect_bounds.dart';
import 'dart:ui' show Offset;
import 'marker.dart';
import 'marker_entity.dart';
import 'marker_hit_test.dart';
import 'marker_icon.dart';
import 'marker_icon_extent.dart';

class MarkerHitPickScreenRect {
  const MarkerHitPickScreenRect({
    required this.anchorScreen,
    required this.widthPx,
    required this.heightPx,
    required this.anchorX,
    required this.anchorY,
  });

  final Offset anchorScreen;
  final double widthPx;
  final double heightPx;
  final double anchorX;
  final double anchorY;

  bool _contains(double dx, double dy, double tolerance) =>
      MarkerHitTest.hitsIconRect(
        dx: dx,
        dy: dy,
        iconWidthPx: widthPx,
        iconHeightPx: heightPx,
        anchorX: anchorX,
        anchorY: anchorY,
        tolerancePx: tolerance,
      );
}

abstract final class MarkerHitPick {
  static const SEARCH_RADIUS_DP = 256.0;
  static const _minMeasuredPx = 4.0;
  static const _maxEpsilonDeg = 1.0;

  static int? pickIndex(
      Offset touch, List<MarkerHitPickScreenRect> rects, double tolerancePx) {
    int? exact;
    int? near;
    var exactY = -double.infinity;
    var nearDistanceSquared = double.infinity;
    for (var i = 0; i < rects.length; i++) {
      final rect = rects[i];
      final dx = touch.dx - rect.anchorScreen.dx;
      final dy = touch.dy - rect.anchorScreen.dy;
      if (rect._contains(dx, dy, 0)) {
        if (rect.anchorScreen.dy > exactY) {
          exact = i;
          exactY = rect.anchorScreen.dy;
        }
      } else if (exact == null && rect._contains(dx, dy, tolerancePx)) {
        final distance = dx * dx + dy * dy;
        if (distance < nearDistanceSquared) {
          near = i;
          nearDistanceSquared = distance;
        }
      }
    }
    return exact ?? near;
  }

  static GeoRectBounds? searchBounds(GeoPointInterface position,
      Offset touchScreen, Offset? Function(GeoPointInterface) project,
      {double density = 1}) {
    // Screen offsets from a Flutter MapViewHolder are logical pixels, which
    // are already dp. android-sdk multiplies by the display density because
    // its offsets are physical pixels; the same multiplication here would
    // make the touch target devicePixelRatio times too large.
    final scale = density;
    var epsilon = 1e-4;
    late double pxPerDegLat;
    late double pxPerDegLon;
    while (true) {
      final north = project(GeoPoint(
          latitude: position.latitude + epsilon,
          longitude: position.longitude));
      final east = project(GeoPoint(
          latitude: position.latitude,
          longitude: position.longitude + epsilon));
      if (north == null || east == null) return null;
      final dLat = _distance(north, touchScreen);
      final dLon = _distance(east, touchScreen);
      pxPerDegLat = dLat / epsilon;
      pxPerDegLon = dLon / epsilon;
      if ((dLat >= _minMeasuredPx && dLon >= _minMeasuredPx) ||
          epsilon >= _maxEpsilonDeg) break;
      epsilon *= 10;
    }
    if (!(pxPerDegLat > 0) || !(pxPerDegLon > 0)) return null;
    final halfLat = SEARCH_RADIUS_DP * scale / pxPerDegLat;
    final halfLon = SEARCH_RADIUS_DP * scale / pxPerDegLon;
    return GeoRectBounds(
      southWest: GeoPoint(
          latitude: math.max(-90, position.latitude - halfLat),
          longitude: position.longitude - halfLon),
      northEast: GeoPoint(
          latitude: math.min(90, position.latitude + halfLat),
          longitude: position.longitude + halfLon),
    );
  }

  static double _distance(Offset a, Offset b) {
    final dx = a.dx - b.dx;
    final dy = a.dy - b.dy;
    return math.sqrt(dx * dx + dy * dy);
  }

  static E? pick<E extends MarkerEntityInterface<Object?>>(
    Offset touchScreen,
    List<E> candidates,
    Offset? Function(GeoPointInterface) project, {
    MarkerIconInterface? defaultIcon,
    double density = 1,
  }) =>
      pickBy(touchScreen, candidates, (entity) => entity.state, project,
          defaultIcon: defaultIcon, density: density);

  static T? pickBy<T>(
    Offset touchScreen,
    List<T> candidates,
    MarkerState Function(T) stateOf,
    Offset? Function(GeoPointInterface) project, {
    MarkerIconInterface? defaultIcon,
    double density = 1,
  }) {
    // Screen offsets from a Flutter MapViewHolder are logical pixels, which
    // are already dp. android-sdk multiplies by the display density because
    // its offsets are physical pixels; the same multiplication here would
    // make the touch target devicePixelRatio times too large.
    final scale = density;
    final projected = <T>[];
    final rects = <MarkerHitPickScreenRect>[];
    for (final candidate in candidates) {
      final state = stateOf(candidate);
      final anchorScreen = project(state.position);
      if (anchorScreen == null) continue;
      final icon = state.icon ?? defaultIcon;
      final size = (icon?.iconSize ?? 48) * (icon?.scale ?? 1) * scale;
      final extent =
          icon == null ? MarkerIconExtent.square : MarkerIconExtent.ratio(icon);
      projected.add(candidate);
      rects.add(MarkerHitPickScreenRect(
        anchorScreen: anchorScreen,
        widthPx: size * extent.width,
        heightPx: size * extent.height,
        anchorX: icon?.anchor.dx ?? 0.5,
        anchorY: icon?.anchor.dy ?? 1,
      ));
    }
    final index = pickIndex(touchScreen, rects, 14 * scale);
    return index == null ? null : projected[index];
  }
}
