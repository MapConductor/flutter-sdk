import 'dart:math' as math;

import 'package:flatter_for_googlemaps/flatter_for_googlemaps.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

void main() {
  test('unified zoom is the native zoom; bearing becomes heading', () {
    final camera = MapCameraPosition(
      position: const GeoPoint.fromLatLong(35, 139),
      zoom: 15.25,
      bearing: 25,
      tilt: 45,
    );
    final native = camera.toCameraPosition();
    expect(native.zoom, 15.25);
    expect(native.bearing, closeTo(335, 1e-9));
    expect(native.tilt, 45);
    expect(native.target.latitude, 35);
    expect(native.target.longitude, 139);

    final back = native.toMapCameraPosition();
    expect(back.zoom, 15.25);
    expect(back.bearing, closeTo(25, 1e-9));
    expect(back.tilt, 45);
    expect(back.fov, GOOGLE_VERTICAL_FOV);
    // android-sdk's CameraPosition.toMapCameraPosition puts the altitude on
    // the position.
    expect(
      back.position.altitude,
      closeTo(
        const ZoomAltitudeConverter().zoomLevelToAltitude(
          zoomLevel: 15.25,
          latitude: 35,
          tilt: 45,
        ),
        1e-6,
      ),
    );
  });

  test('tilt is clamped to the 0-60 Google accepts', () {
    final native = MapCameraPosition(
      position: const GeoPoint.fromLatLong(0, 0),
      zoom: 3,
      tilt: 80,
    ).toCameraPosition();
    expect(native.tilt, 60);
  });

  test('negative tilt looks up: target moves forward, zoom out', () {
    const origin = GeoPoint.fromLatLong(35, 139);
    final camera = MapCameraPosition(
      position: origin,
      zoom: 15,
      bearing: 0,
      tilt: -30,
    );
    final native = camera.toCameraPosition();
    expect(native.tilt, 30);
    // Facing north: the ground target is north of the eye.
    expect(native.target.latitude, greaterThan(35));
    expect(native.target.longitude, closeTo(139, 1e-9));
    final converter = const ZoomAltitudeConverter();
    final altitude = converter.zoomLevelToAltitude(
      zoomLevel: 15,
      latitude: 35,
      tilt: 0,
    );
    final forward = Spherical.computeDistanceBetween(
      origin,
      GeoPoint.fromLatLong(native.target.latitude, native.target.longitude),
    );
    expect(forward, closeTo(altitude * math.tan(math.pi / 6), 1e-3));
    expect(native.zoom, lessThan(15));
  });

  test('a plugin camera converts back', () {
    const native = gm.CameraPosition(
      target: gm.LatLng(-33.95, 151.18),
      zoom: 10,
      bearing: 90,
    );
    final camera = mapConductorCameraPosition(native);
    expect(camera.position.latitude, -33.95);
    expect(camera.position.longitude, 151.18);
    expect(camera.bearing, closeTo(270, 1e-9));
    expect(camera.tilt, 0);
  });
}
