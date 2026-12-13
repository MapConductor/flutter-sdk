import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const center = GeoPoint.fromLatLong(35.681236, 139.767125);
  final camera = MapCameraPosition(position: center, zoom: 12);

  Offset? project(GeoPoint point, MapCameraPosition camera,
          {double width = 400, double height = 800}) =>
      WebMercatorScreenProjection.toScreenOffset(
        point,
        camera,
        widthPx: width,
        heightPx: height,
      );

  test('camera center projects to the viewport center', () {
    final p = project(center, camera)!;
    expect(p.dx, closeTo(200, 1e-3));
    expect(p.dy, closeTo(400, 1e-3));
  });

  test('east projects right and north projects up', () {
    final east =
        project(center.copy(longitude: center.longitude + 0.05), camera)!;
    final north =
        project(center.copy(latitude: center.latitude + 0.05), camera)!;
    expect(east.dx, greaterThan(200));
    expect(east.dy, closeTo(400, 1e-3));
    expect(north.dx, closeTo(200, 1e-3));
    expect(north.dy, lessThan(400));
  });

  test('one zoom level doubles screen displacement', () {
    final target = center.copy(longitude: 139.8);
    final a = project(target, camera)!;
    final b = project(target, camera.copy(zoom: 13))!;
    expect((b.dx - 200) / (a.dx - 200), closeTo(2, 1e-4));
  });

  test('bearing 90 places west above center', () {
    final rotated = camera.copy(bearing: 90);
    final west =
        project(center.copy(longitude: center.longitude - 0.05), rotated)!;
    final east =
        project(center.copy(longitude: center.longitude + 0.05), rotated)!;
    expect(west.dx, closeTo(200, 1e-3));
    expect(west.dy, lessThan(400));
    expect(east.dy, greaterThan(400));
  });

  test('screen projection uses the short arc across the antimeridian', () {
    final nearMeridian = MapCameraPosition(
      position: const GeoPoint.fromLatLong(0, 179.9),
      zoom: 8,
    );
    final p = project(const GeoPoint.fromLatLong(0, -179.9), nearMeridian)!;
    expect(p.dx, allOf(greaterThan(200), lessThan(400)));
  });

  test('a viewport with zero dimensions cannot project points', () {
    expect(
        project(const GeoPoint.fromLatLong(0, 0), camera, width: 0, height: 0),
        isNull);
  });

  test('world width at zoom zero is 256 logical pixels', () {
    final zoomZero =
        MapCameraPosition(position: const GeoPoint.fromLatLong(0, 0), zoom: 0);
    final quarter = project(const GeoPoint.fromLatLong(0, 90), zoomZero)!;
    expect(quarter.dx, closeTo(264, 1e-3));
    expect(quarter.dy, closeTo(400, 1e-3));
  });

  test('screen projection round trips at nonzero bearing', () {
    final rotated = camera.copy(bearing: 33);
    const target = GeoPoint.fromLatLong(35.7, 139.8);
    final screen = project(target, rotated)!;
    final back = WebMercatorScreenProjection.fromScreenOffset(
      screen,
      rotated,
      widthPx: 400,
      heightPx: 800,
    )!;
    expect(back.latitude, closeTo(target.latitude, 1e-4));
    expect(back.longitude, closeTo(target.longitude, 1e-4));
  });
}
