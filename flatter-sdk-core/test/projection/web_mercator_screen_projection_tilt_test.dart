import 'dart:math' as math;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

const _width = 866.0;
const _height = 1370.0;
const _fov = 36.87;
const _center = GeoPoint.fromLatLong(35.6812, 139.7671);

Offset reference(double dx, double dy, double tilt, double heading) {
  final angle = -heading * math.pi / 180;
  final gx = dx * math.cos(angle) - dy * math.sin(angle);
  final gy = dx * math.sin(angle) + dy * math.cos(angle);
  final t = tilt * math.pi / 180;
  final d = _height / 2 / math.tan(_fov * math.pi / 360);
  final vy = gy - d * math.sin(t);
  final vz = -d * math.cos(t);
  final depth = -vy * math.sin(t) - vz * math.cos(t);
  final up = -vy * math.cos(t) + vz * math.sin(t);
  return Offset(_width / 2 + d * gx / depth, _height / 2 - d * up / depth);
}

void main() {
  test(
      'matches an independently constructed 3D camera at each tilt and bearing',
      () {
    final c = WebMercator.project(_center);
    const worldPerMeter = (256 * 32768) / (2 * WEB_MERCATOR_MAX_EXTENT_METERS);
    for (final tilt in [0.0, 30.0, 60.0]) {
      for (final bearing in [0.0, 90.0, -90.0, 30.0]) {
        final camera = MapCameraPosition(
            position: _center, zoom: 15, bearing: bearing, tilt: tilt);
        for (final point in const [
          GeoPoint.fromLatLong(35.6852, 139.7671),
          GeoPoint.fromLatLong(35.6772, 139.7711),
          GeoPoint.fromLatLong(35.6812, 139.7611),
          GeoPoint.fromLatLong(35.6840, 139.7700),
        ]) {
          final projected = WebMercator.project(point);
          final expected = reference(
            (projected.x - c.x) * worldPerMeter,
            (c.y - projected.y) * worldPerMeter,
            tilt,
            -bearing,
          );
          final actual = WebMercatorScreenProjection.toScreenOffset(
            point,
            camera,
            widthPx: _width,
            heightPx: _height,
            fovDegrees: _fov,
          )!;
          expect(actual.dx, closeTo(expected.dx, 0.05),
              reason: 'tilt=$tilt bearing=$bearing');
          expect(actual.dy, closeTo(expected.dy, 0.05),
              reason: 'tilt=$tilt bearing=$bearing');
        }
      }
    }
  });

  test('round trips at each tilt and bearing', () {
    for (final tilt in [0.0, 30.0, 60.0]) {
      for (final bearing in [0.0, 90.0, -90.0]) {
        final camera = MapCameraPosition(
            position: _center, zoom: 16, bearing: bearing, tilt: tilt);
        for (final offset in const [
          Offset(100, 100),
          Offset(433, 685),
          Offset(800, 1300),
          Offset(433, 20),
        ]) {
          final geo = WebMercatorScreenProjection.fromScreenOffset(
            offset,
            camera,
            widthPx: _width,
            heightPx: _height,
            fovDegrees: _fov,
          )!;
          final back = WebMercatorScreenProjection.toScreenOffset(
            geo,
            camera,
            widthPx: _width,
            heightPx: _height,
            fovDegrees: _fov,
          )!;
          expect(back.dx, closeTo(offset.dx, 0.01));
          expect(back.dy, closeTo(offset.dy, 0.01));
        }
      }
    }
  });

  test('missing FOV or zero tilt uses flat projection', () {
    const point = GeoPoint.fromLatLong(35.6852, 139.7700);
    final flat =
        MapCameraPosition(position: _center, zoom: 15, bearing: 30, tilt: 0);
    Offset? project(MapCameraPosition camera, {double? fov}) =>
        WebMercatorScreenProjection.toScreenOffset(
          point,
          camera,
          widthPx: _width,
          heightPx: _height,
          fovDegrees: fov,
        );
    expect(project(flat, fov: _fov), project(flat));
    expect(project(flat.copy(tilt: 45)), project(flat));
  });

  test('a ray above the horizon has no ground point', () {
    final camera = MapCameraPosition(position: _center, zoom: 15, tilt: 85);
    GeoPoint? unproject(Offset offset) =>
        WebMercatorScreenProjection.fromScreenOffset(
          offset,
          camera,
          widthPx: _width,
          heightPx: _height,
          fovDegrees: _fov,
        );
    expect(unproject(const Offset(433, 0)), isNull);
    final midpoint = unproject(const Offset(433, 685))!;
    expect(
        Spherical.computeDistanceBetween(midpoint, _center), closeTo(0, 0.01));
  });
}
