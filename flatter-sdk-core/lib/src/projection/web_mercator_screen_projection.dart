import 'dart:math' as math;

import '../features/geo_point.dart';
import '../map/camera_bearing.dart';
import '../map/map_camera_position_base.dart';
import 'dart:ui' show Offset;
import '../spherical/spherical.dart' show toRadians;
import 'projected_point.dart';
import 'web_mercator.dart';

/// Projects between geographic and screen coordinates on a Web Mercator map.
/// Viewport dimensions and the zoom-0 world size use logical pixels.
abstract final class WebMercatorScreenProjection {
  static const _worldSizeAtZoom0 = 256.0;
  static const _extent = 2 * WEB_MERCATOR_MAX_EXTENT_METERS;

  static Offset? toScreenOffset(
    GeoPointInterface position,
    MapCameraPosition camera, {
    required double widthPx,
    required double heightPx,
    double? fovDegrees,
  }) {
    if (widthPx <= 0 || heightPx <= 0) return null;
    final worldSize = _worldSizeAtZoom0 * math.pow(2, camera.zoom);
    final center = _normalize(camera.position);
    final target = _normalize(position);
    var dx = target.x - center.x;
    if (dx > 0.5) dx -= 1;
    if (dx < -0.5) dx += 1;

    var sx = dx * worldSize;
    var sy = (target.y - center.y) * worldSize;
    if (camera.bearing != 0) {
      (sx, sy) =
          _rotate(sx, sy, -CameraBearing.toNativeHeading(camera.bearing));
    }
    final distance = _cameraDistance(camera, heightPx, fovDegrees);
    if (distance != null) {
      final tilt = toRadians(camera.tilt);
      final depth = distance - sy * math.sin(tilt);
      if (depth <= 0) return null;
      final scale = distance / depth;
      sx *= scale;
      sy *= math.cos(tilt) * scale;
    }
    final x = widthPx / 2 + sx;
    final y = heightPx / 2 + sy;
    return x.isFinite && y.isFinite ? Offset(x, y) : null;
  }

  static GeoPoint? fromScreenOffset(
    Offset offset,
    MapCameraPosition camera, {
    required double widthPx,
    required double heightPx,
    double? fovDegrees,
  }) {
    if (widthPx <= 0 || heightPx <= 0) return null;
    var sx = offset.dx - widthPx / 2;
    var sy = offset.dy - heightPx / 2;
    final distance = _cameraDistance(camera, heightPx, fovDegrees);
    if (distance != null) {
      final tilt = toRadians(camera.tilt);
      final denominator = distance * math.cos(tilt) + sy * math.sin(tilt);
      if (denominator <= 0) return null;
      final ground = sy * distance / denominator;
      sx *= (distance - ground * math.sin(tilt)) / distance;
      sy = ground;
    }
    if (camera.bearing != 0) {
      (sx, sy) = _rotate(sx, sy, CameraBearing.toNativeHeading(camera.bearing));
    }
    final worldSize = _worldSizeAtZoom0 * math.pow(2, camera.zoom);
    final center = _normalize(camera.position);
    final wx = center.x + sx / worldSize;
    final wy = center.y + sy / worldSize;
    if (!wx.isFinite || !wy.isFinite) return null;
    final point = WebMercator.unproject(ProjectedPoint(
      (wx - wx.floorToDouble() - 0.5) * _extent,
      (0.5 - wy) * _extent,
    ));
    return point.latitude.isFinite && point.longitude.isFinite
        ? GeoPoint.from(point)
        : null;
  }

  static (double, double) _rotate(double x, double y, double degrees) {
    final angle = toRadians(degrees);
    final cos = math.cos(angle);
    final sin = math.sin(angle);
    return (x * cos - y * sin, x * sin + y * cos);
  }

  static double? _cameraDistance(
      MapCameraPosition camera, double heightPx, double? fovDegrees) {
    if (fovDegrees == null || fovDegrees <= 0 || camera.tilt == 0) return null;
    return heightPx / 2 / math.tan(toRadians(fovDegrees) / 2);
  }

  static ({double x, double y}) _normalize(GeoPointInterface position) {
    final point = WebMercator.project(position);
    return (x: 0.5 + point.x / _extent, y: 0.5 - point.y / _extent);
  }
}
