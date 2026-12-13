import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final tilt in [-35.0, 0.0, 45.0]) {
    test('camera snapshot recovers logical tilt $tilt and zoom', () {
      final camera = MapCameraPosition(
        position: const GeoPoint.fromLatLong(35, 139),
        tilt: tilt,
        zoom: 15,
        bearing: 25,
      );
      final snapshot = MapLibreCameraStateSnapshot(
        cameraPosition: camera.toCameraPosition(),
        logicalTiltHint: tilt,
      );
      final result = snapshot.toMapCameraPosition();
      expect(result.zoom, closeTo(15, 1e-9));
      expect(result.bearing, closeTo(25, 1e-9));
      expect(result.tilt, tilt);
      // Android MapCameraPosition.kt recomputes altitude at the shifted
      // latitude. Its two spherical offsets are not exact inverses.
      if (tilt < 0) {
        expect(
          snapshot.cameraPosition.target.latitude,
          closeTo(35.036597220238825, 1e-10),
        );
        expect(
          snapshot.cameraPosition.target.longitude,
          closeTo(138.97915645385132, 1e-10),
        );
        expect(result.position.latitude, closeTo(35.00001281612306, 1e-10));
        expect(result.position.longitude, closeTo(138.99998135429934, 1e-10));
      } else {
        expect(result.position.latitude, 35);
        expect(result.position.longitude, 139);
      }
      expect(result.fov, 36.87);
    });
  }
}
