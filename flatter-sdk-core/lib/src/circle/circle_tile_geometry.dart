import '../shapetile/gl_shape_scene.dart' show GlShapeScene, toTilePixels;
import '../shapetile/shape_tile_renderer.dart' show ShapeTilePainter;
import '../internal_map_conductor_api.dart';
import '../utils_domain.dart';
import 'dart:math' as math;
import 'dart:typed_data';

import '../features/geo_point.dart';
import '../geometry/circle_geometry.dart';
import '../polygon/polygon_tile_geometry.dart';
import '../projection/earth.dart';
import '../projection/web_mercator.dart';
import '../spherical/spherical.dart' show toDegrees, toRadians;
import 'circle.dart';

const _dotRadius = 0.5;
const _arcTolerance = 0.25;

@InternalMapConductorApi()
class CircleExtent {
  const CircleExtent(this.north, this.south, this.dLng, this.overPole);
  final double north;
  final double south;
  final double dLng;
  final bool overPole;
}

CircleExtent circleExtent(double latitude, double radiusMeters, bool geodesic) {
  final phi = toRadians(latitude);
  if (geodesic) {
    final delta = radiusMeters / Earth.RADIUS_METERS;
    final deltaDeg = toDegrees(delta);
    final sin = math.sin(delta);
    final cos = math.cos(phi);
    final overPole = sin >= cos;
    final dLng =
        overPole ? 180.0 : toDegrees(math.asin(math.min(1, sin / cos)));
    return CircleExtent(
        latitude + deltaDeg, latitude - deltaDeg, dLng, overPole);
  }
  const metersPerDegree = Earth.CIRCUMFERENCE_METERS / 360;
  final dLat = radiusMeters / metersPerDegree;
  final dLng = radiusMeters / (metersPerDegree * math.max(math.cos(phi), 1e-6));
  return CircleExtent(latitude + dLat, latitude - dLat, dLng, false);
}

bool canTileCircle(CircleState state) {
  final lat = state.center.latitude;
  final lngRaw = state.center.longitude;
  final radius = state.radiusMeters;
  if (!lat.isFinite || !lngRaw.isFinite || !radius.isFinite || radius <= 0)
    return false;
  final extent = circleExtent(lat, radius, state.geodesic);
  if (extent.overPole ||
      extent.north >= WEB_MERCATOR_MAX_LATITUDE ||
      extent.south <= -WEB_MERCATOR_MAX_LATITUDE) return false;
  final lng = _normalizeLongitude(lngRaw);
  return lng - extent.dLng > -180 && lng + extent.dLng < 180;
}

double _normalizeLongitude(double longitude) => (longitude + 180) % 360 - 180;

@InternalMapConductorApi()
class TileCircle {
  const TileCircle({
    required this.latitude,
    required this.longitude,
    required this.radiusMeters,
    required this.geodesic,
    required this.x,
    required this.y,
    required this.halfWidth,
    required this.northY,
    required this.southY,
    required this.bbox,
    required this.fill,
    required this.stroke,
    required this.strokeWidth,
  });

  final double latitude;
  final double longitude;
  final double radiusMeters;
  final bool geodesic;
  final double x;
  final double y;
  final double halfWidth;
  final double northY;
  final double southY;
  final Float64List bbox;
  final int fill;
  final int stroke;
  final double strokeWidth;

  bool get fillVisible => isVisibleColor(fill);
  bool get strokeVisible => strokeWidth > 0 && isVisibleColor(stroke);

  double get maximumRadius =>
      math.max(halfWidth, math.max(y - northY, southY - y));

  static final _ringCache = <TileCircle, Float64List>{};

  Float64List get mercatorRing {
    final cached = _ringCache.remove(this);
    final ring = cached ??
        toMercatorRing(circleToRing(
          center: GeoPoint(latitude: latitude, longitude: longitude),
          radiusMeters: radiusMeters,
          geodesic: geodesic,
        ));
    _ringCache[this] = ring;
    if (_ringCache.length > 4096) _ringCache.remove(_ringCache.keys.first);
    return ring;
  }

  bool matches(CircleState state) =>
      latitude == state.center.latitude &&
      longitude == _normalizeLongitude(state.center.longitude) &&
      radiusMeters == state.radiusMeters &&
      geodesic == state.geodesic &&
      fill == state.fillColor.toARGB32() &&
      stroke == state.strokeColor.toARGB32() &&
      strokeWidth == state.strokeWidth;

  static TileCircle? from(CircleState state) {
    if (!canTileCircle(state)) return null;
    final lat = state.center.latitude;
    final lng = _normalizeLongitude(state.center.longitude);
    final extent = circleExtent(lat, state.radiusMeters, state.geodesic);
    final x = (lng + 180) / 360;
    final y = mercatorY(lat);
    final halfWidth = extent.dLng / 360;
    final northY = mercatorY(extent.north);
    final southY = mercatorY(extent.south);
    return TileCircle(
        latitude: lat,
        longitude: lng,
        radiusMeters: state.radiusMeters,
        geodesic: state.geodesic,
        x: x,
        y: y,
        halfWidth: halfWidth,
        northY: northY,
        southY: southY,
        bbox: Float64List.fromList(
            [x - halfWidth, northY, x + halfWidth, southY]),
        fill: state.fillColor.toARGB32(),
        stroke: state.strokeColor.toARGB32(),
        strokeWidth: state.strokeWidth);
  }
}

@InternalMapConductorApi()
sealed class CircleTileShape {
  const CircleTileShape();
}

@InternalMapConductorApi()
final class CircleTileDot extends CircleTileShape {
  const CircleTileDot(this.x, this.y);
  final double x;
  final double y;
}

@InternalMapConductorApi()
final class CircleTileArc extends CircleTileShape {
  const CircleTileArc(this.cx, this.cy, this.radius, {required this.outlined});
  final double cx;
  final double cy;
  final double radius;
  final bool outlined;
}

@InternalMapConductorApi()
final class CircleTileRing extends CircleTileShape {
  const CircleTileRing(this.points, {required this.outlined});
  final Float64List points;
  final bool outlined;
}

CircleTileShape simplifyCircle(TileCircle circle, double scale) {
  final cx = circle.x * scale;
  final cy = circle.y * scale;
  final rx = circle.halfWidth * scale;
  final north = (circle.y - circle.northY) * scale;
  final south = (circle.southY - circle.y) * scale;
  final maximum = math.max(rx, math.max(north, south));
  if (maximum < _dotRadius)
    return CircleTileDot(cx.floorToDouble(), cy.floorToDouble());
  final outlined = 2 * maximum >= MIN_OUTLINED_PX;
  if (math.max((north - rx).abs(), (south - rx).abs()) <= _arcTolerance) {
    return CircleTileArc(cx, cy, rx, outlined: outlined);
  }
  final simplified = simplifyRing(circle.mercatorRing, scale);
  return simplified == null
      ? CircleTileArc(cx, cy, rx, outlined: outlined)
      : CircleTileRing(simplified, outlined: outlined);
}

int effectiveZIndex(CircleState state) =>
    state.zIndex ?? calculateZIndex(state.center);

class CircleTilePainter extends ShapeTilePainter<TileCircle, CircleTileShape> {
  @override
  bool get thinSubpixelOverlaps => true;
  @override
  List<double> bbox(TileCircle item) => item.bbox;
  @override
  double strokeWidth(TileCircle item) =>
      item.strokeVisible ? item.strokeWidth : 0;
  @override
  bool isVisible(TileCircle item) => item.fillVisible || item.strokeVisible;
  @override
  CircleTileShape simplify(TileCircle item, double scale) =>
      simplifyCircle(item, scale);

  @override
  int? subpixelSlot(TileCircle item, double scale, double originX,
      double originY, int tileSize) {
    if (item.maximumRadius * scale >= 0.5) return null;
    final x = (item.x * scale).floor() - originX;
    final y = (item.y * scale).floor() - originY;
    return x >= 0 && x < tileSize && y >= 0 && y < tileSize
        ? y.toInt() * tileSize + x.toInt()
        : -1;
  }

  @override
  bool record(GlShapeScene scene, TileCircle item, CircleTileShape shape,
      double originX, double originY, double r) {
    if (!isVisible(item)) return false;
    final fill = item.fillVisible ? item.fill : 0;
    switch (shape) {
      case CircleTileDot(:final x, :final y):
        scene.addCircle((x - originX) * r, (y - originY) * r, r, r,
            item.fillVisible ? item.fill : item.stroke, 0,
            kind: 1);
      case CircleTileArc(:final cx, :final cy, :final radius, :final outlined):
        final stroke = outlined && item.strokeVisible ? item.stroke : 0;
        if (fill == 0 && stroke == 0) return false;
        scene.addCircle((cx - originX) * r, (cy - originY) * r, radius * r,
            stroke == 0 ? 0 : item.strokeWidth * r, fill, stroke);
      case CircleTileRing(:final points, :final outlined):
        final stroke = outlined && item.strokeVisible ? item.stroke : 0;
        if (fill == 0 && stroke == 0) return false;
        scene.addPolygon([toTilePixels(points, originX, originY, r)],
            fill: fill, outline: stroke, strokeWidth: item.strokeWidth * r);
    }
    return true;
  }
}
