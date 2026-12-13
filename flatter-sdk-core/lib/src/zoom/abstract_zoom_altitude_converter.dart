abstract class AbstractZoomAltitudeConverter {
  const AbstractZoomAltitudeConverter(this.zoom0Altitude);

  static const DEFAULT_ZOOM0_ALTITUDE = 171319879.0;
  static const ZOOM_FACTOR = 2.0;
  static const MIN_ZOOM_LEVEL = 0.0;
  static const MAX_ZOOM_LEVEL = 22.0;
  static const MIN_ALTITUDE = 100.0;
  static const MAX_ALTITUDE = 50000000.0;
  static const MIN_COS_LAT = 0.01;
  static const MIN_COS_TILT = 0.05;
  static const WEB_MERCATOR_INITIAL_MPP_256 = 156543.033928;

  final double zoom0Altitude;

  double zoomLevelToAltitude(
      {required double zoomLevel,
      required double latitude,
      required double tilt});
  double altitudeToZoomLevel(
      {required double altitude,
      required double latitude,
      required double tilt});
}
