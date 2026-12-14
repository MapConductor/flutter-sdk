part of 'google_map_view_controller.dart';

const _converter = ZoomAltitudeConverter(
  zoom0Altitude: AbstractZoomAltitudeConverter.DEFAULT_ZOOM0_ALTITUDE,
);

/// Google Maps（Android）のカメラの縦方向の視野角（度）。SDK に取得 API は無い。
/// 地図の大きさによらず一定で、TB520FU の縦・横・半分の大きさで 30° を実測した
/// （焦点距離 ≈ 地図の高さ × 1.86）。web の Google Maps JS（ベクター地図）の約 25° とは違う。
const GOOGLE_VERTICAL_FOV = 30.0;

/// android-sdk の `MapCameraPosition.toCameraPosition()`。
gm.CameraPosition googleCameraPosition(MapCameraPosition camera) {
  final heading = CameraBearing.toNativeHeading(camera.bearing);
  if (camera.tilt >= 0) {
    return gm.CameraPosition(
      target: googleLatLng(camera.position),
      zoom: camera.zoom,
      tilt: camera.tilt.clamp(0.0, 60.0),
      bearing: heading,
    );
  }
  // tilt < 0: 水平線より abs(tilt) 度上方を向く（仰角ビュー）
  // カメラ eye を固定したまま bearing 方向の前方を見る。
  // Google Maps は上向き pitch を表現できないため、地面ターゲットをカメラ真下から
  // bearing 方向に altitude * tan(|tilt|) メートル前方へ置き、同じ eye 位置・高さを再現する。
  final tiltAbsDeg = camera.tilt.abs().clamp(0.0, 60.0);
  final tiltAbsRad = tiltAbsDeg * math.pi / 180;
  final altitude = _converter.zoomLevelToAltitude(
    zoomLevel: camera.zoom,
    latitude: camera.position.latitude,
    tilt: 0,
  );
  final distanceForward = altitude * math.tan(tiltAbsRad);
  final target = Spherical.computeOffset(
    origin: camera.position,
    distance: distanceForward,
    heading: heading,
  );
  final adjustedZoom = _converter.altitudeToZoomLevel(
    altitude: altitude / math.cos(tiltAbsRad),
    latitude: target.latitude,
    tilt: 0,
  );
  return gm.CameraPosition(
    target: googleLatLng(target),
    zoom: adjustedZoom,
    tilt: tiltAbsDeg,
    bearing: heading,
  );
}

extension GoogleMapCameraPositionConversion on MapCameraPosition {
  /// android-sdk の `MapCameraPosition.toCameraPosition()`。
  gm.CameraPosition toCameraPosition() => googleCameraPosition(this);
}

/// android-sdk の `CameraPosition.toMapCameraPosition()`。
MapCameraPosition mapConductorCameraPosition(
  gm.CameraPosition camera, {
  MapPaddingsInterface paddings = MapPaddings.Zeros,
}) {
  final altitude = _converter.zoomLevelToAltitude(
    zoomLevel: camera.zoom,
    latitude: camera.target.latitude,
    tilt: camera.tilt,
  );
  return MapCameraPosition(
    position: GeoPoint(
      latitude: camera.target.latitude,
      longitude: camera.target.longitude,
      altitude: altitude,
    ),
    zoom: camera.zoom,
    bearing: CameraBearing.bearingFromNativeHeading(camera.bearing),
    tilt: camera.tilt,
    paddings: paddings,
    fov: GOOGLE_VERTICAL_FOV,
  );
}

extension GoogleMapNativeCameraPositionConversion on gm.CameraPosition {
  /// android-sdk の `CameraPosition.toMapCameraPosition()`。
  MapCameraPosition toMapCameraPosition({
    MapPaddingsInterface paddings = MapPaddings.Zeros,
  }) => mapConductorCameraPosition(this, paddings: paddings);
}
