import 'dart:math' as math;

import '../features/geo_point.dart';
import '../spherical/spherical.dart';
import '../zoom/abstract_zoom_altitude_converter.dart';
import 'camera_bearing.dart';
import 'map_camera_position_base.dart';
import 'map_paddings_impl.dart';

abstract final class CameraPaddingEmulation {
  static const _maxRayAngleDeg = 89.0;

  static MapCameraPosition toNativeCamera(
    MapCameraPosition camera, {
    required double? fov,
    required double viewportHeight,
  }) {
    if (_isZero(camera.paddings)) return camera;
    final center = centerForTarget(
      target: camera.position,
      zoom: camera.zoom,
      tilt: camera.tilt,
      heading: CameraBearing.toNativeHeading(camera.bearing),
      paddings: camera.paddings,
      fov: fov,
      viewportHeight: viewportHeight,
    );
    return camera.copy(position: center, paddings: MapPaddings.Zeros);
  }

  static MapCameraPosition fromNativeCamera(
    MapCameraPosition camera, {
    required MapPaddingsInterface? paddings,
    required double? fov,
    required double viewportHeight,
  }) {
    final effective = paddings ?? MapPaddings.Zeros;
    if (_isZero(effective))
      return camera.copy(paddings: MapPaddings.Zeros, fov: fov);
    final target = targetForCenter(
      center: camera.position,
      zoom: camera.zoom,
      tilt: camera.tilt,
      heading: CameraBearing.toNativeHeading(camera.bearing),
      paddings: effective,
      fov: fov,
      viewportHeight: viewportHeight,
    );
    return camera.copy(position: target, paddings: effective, fov: fov);
  }

  static bool _isZero(MapPaddingsInterface? p) =>
      p == null || (p.top == 0 && p.left == 0 && p.bottom == 0 && p.right == 0);

  static GeoPoint centerForTarget({
    required GeoPointInterface target,
    required double zoom,
    required double tilt,
    required double heading,
    required MapPaddingsInterface? paddings,
    required double? fov,
    required double viewportHeight,
  }) {
    var center = GeoPoint.from(target);
    for (var iteration = 0; iteration < 2; iteration++) {
      final offset = groundOffset(
        paddings: paddings,
        zoom: zoom,
        latitude: center.latitude,
        tilt: tilt,
        fov: fov,
        viewportHeight: viewportHeight,
      );
      if (offset == null) return GeoPoint.from(target);
      center = _move(target, -offset.forward, -offset.right, heading);
    }
    return center;
  }

  static GeoPoint targetForCenter({
    required GeoPointInterface center,
    required double zoom,
    required double tilt,
    required double heading,
    required MapPaddingsInterface? paddings,
    required double? fov,
    required double viewportHeight,
  }) {
    final offset = groundOffset(
      paddings: paddings,
      zoom: zoom,
      latitude: center.latitude,
      tilt: tilt,
      fov: fov,
      viewportHeight: viewportHeight,
    );
    if (offset == null) return GeoPoint.from(center);
    return _move(center, offset.forward, offset.right, heading);
  }

  static ({double forward, double right})? groundOffset({
    required MapPaddingsInterface? paddings,
    required double zoom,
    required double latitude,
    required double tilt,
    required double? fov,
    required double viewportHeight,
  }) {
    if (paddings == null) return null;
    final dx = (paddings.left - paddings.right) / 2;
    final dy = (paddings.top - paddings.bottom) / 2;
    if (dx.abs() < 1e-9 && dy.abs() < 1e-9) return null;
    final metersPerDp =
        AbstractZoomAltitudeConverter.WEB_MERCATOR_INITIAL_MPP_256 *
            math.cos(toRadians(math.max(-85, math.min(85, latitude)))) /
            math.pow(2, zoom);
    final t = toRadians(math.max(0, math.min(_maxRayAngleDeg, tilt)));
    if (fov == null || t == 0 || viewportHeight <= 0) {
      return (forward: -dy * metersPerDp, right: dx * metersPerDp);
    }
    if (fov <= 0) {
      return (
        forward: -dy * metersPerDp / math.max(math.cos(t), 0.05),
        right: dx * metersPerDp
      );
    }
    final f = viewportHeight / 2 / math.tan(toRadians(fov) / 2);
    final distance = f * metersPerDp;
    final height = distance * math.cos(t);
    final alpha = math.atan(dy / f);
    final ray = math.min(t - alpha, toRadians(_maxRayAngleDeg));
    final back = distance * math.sin(t) - height * math.tan(ray);
    final depth = height / math.cos(ray) * math.cos(alpha);
    return (forward: -back, right: dx * depth / f);
  }

  static GeoPoint _move(
      GeoPointInterface origin, double forward, double right, double heading) {
    final distance = math.sqrt(forward * forward + right * right);
    if (distance < 1e-9) return GeoPoint.from(origin);
    return Spherical.computeOffset(
        origin: origin,
        distance: distance,
        heading: heading + toDegrees(math.atan2(right, forward)));
  }
}
