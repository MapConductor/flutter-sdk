part of 'maplibre_view_controller.dart';

const _mapLibreFov = 36.87;
const _zoom = ZoomAltitudeConverter();

double _negativeTiltDistance(GeoPoint position, double zoom, double tilt) =>
    _zoom.zoomLevelToAltitude(
      zoomLevel: _zoom.toNativeZoom(zoom),
      latitude: position.latitude,
      tilt: 0,
    ) *
    math.sin(tilt * math.pi / 180) *
    1.83;

ml.CameraPosition mapLibreCameraPosition(MapCameraPosition camera) {
  final heading = CameraBearing.toNativeHeading(camera.bearing);
  var target = camera.position;
  var zoom = camera.zoom;
  final tilt = camera.tilt.abs().clamp(0.0, 60.0);
  if (camera.tilt < 0) {
    target = GeoPoint.from(
      Spherical.computeOffset(
        origin: target,
        distance: _negativeTiltDistance(target, zoom, tilt),
        heading: heading,
      ),
    );
    zoom -= 0.9 * tilt / 60;
  }
  return ml.CameraPosition(
    target: mapLibreLatLng(target),
    zoom: _zoom.toNativeZoom(zoom),
    bearing: heading,
    tilt: tilt,
  );
}

extension MapLibreCameraPositionConversion on MapCameraPosition {
  ml.CameraPosition toCameraPosition() => mapLibreCameraPosition(this);
}

/// Capture padding and logical tilt before awaiting the native visible region.
/// Flutter exposes viewport and padding in logical pixels.
class MapLibreCameraStateSnapshot {
  const MapLibreCameraStateSnapshot({
    required this.cameraPosition,
    this.logicalTiltHint,
    this.paddings = MapPaddings.Zeros,
    this.viewportHeight = 0,
  });
  final ml.CameraPosition cameraPosition;
  final double? logicalTiltHint;
  final MapPaddings paddings;
  final double viewportHeight;
  MapCameraPosition toMapCameraPosition() {
    var center = mapConductorPoint(cameraPosition.target);
    var zoom = _zoom.toUnifiedZoom(cameraPosition.zoom);
    var tilt = cameraPosition.tilt;
    if ((logicalTiltHint ?? 0) < 0 && tilt != 0) {
      tilt = tilt.abs().clamp(0.0, 60.0);
      zoom += .9 * tilt / 60;
      center = GeoPoint.from(
        Spherical.computeOffset(
          origin: center,
          distance: _negativeTiltDistance(center, zoom, tilt),
          heading: cameraPosition.bearing + 180,
        ),
      );
      tilt = -tilt;
    }
    return CameraPaddingEmulation.fromNativeCamera(
      MapCameraPosition(
        position: center,
        zoom: zoom,
        bearing: CameraBearing.bearingFromNativeHeading(cameraPosition.bearing),
        tilt: tilt,
      ),
      paddings: paddings,
      fov: _mapLibreFov,
      viewportHeight: viewportHeight,
    );
  }
}
