import 'dart:math' as math;
import 'abstract_zoom_altitude_converter.dart';

double _clamp(double value, double min, double max) =>
    math.min(math.max(value, min), max);

class WebMercatorZoomAltitudeConverter extends AbstractZoomAltitudeConverter {
  const WebMercatorZoomAltitudeConverter({
    double zoom0Altitude = AbstractZoomAltitudeConverter.DEFAULT_ZOOM0_ALTITUDE,
    this.zoomOffset = 0,
  }) : super(zoom0Altitude);

  final double zoomOffset;
  double zoomOffsetAt(double latitude) => zoomOffset;

  double toUnifiedZoom(double nativeZoom, {double latitude = 0}) => _clamp(
        nativeZoom + zoomOffsetAt(latitude),
        AbstractZoomAltitudeConverter.MIN_ZOOM_LEVEL,
        AbstractZoomAltitudeConverter.MAX_ZOOM_LEVEL,
      );

  double toNativeZoom(double unifiedZoom, {double latitude = 0}) => _clamp(
        unifiedZoom - zoomOffsetAt(latitude),
        AbstractZoomAltitudeConverter.MIN_ZOOM_LEVEL,
        AbstractZoomAltitudeConverter.MAX_ZOOM_LEVEL,
      );

  double cosLatitudeFactor(double latitudeDeg) => math.max(
        AbstractZoomAltitudeConverter.MIN_COS_LAT,
        math.cos(_clamp(latitudeDeg, -85, 85) * math.pi / 180).abs(),
      );

  double cosTiltFactor(double tiltDeg) => math.max(
        AbstractZoomAltitudeConverter.MIN_COS_TILT,
        math.cos(_clamp(tiltDeg, 0, 90) * math.pi / 180),
      );

  @override
  double zoomLevelToAltitude(
      {required double zoomLevel,
      required double latitude,
      required double tilt}) {
    final distance = zoom0Altitude *
        cosLatitudeFactor(latitude) /
        math.pow(AbstractZoomAltitudeConverter.ZOOM_FACTOR,
            toUnifiedZoom(zoomLevel, latitude: latitude));
    return _clamp(
        distance * cosTiltFactor(tilt),
        AbstractZoomAltitudeConverter.MIN_ALTITUDE,
        AbstractZoomAltitudeConverter.MAX_ALTITUDE);
  }

  @override
  double altitudeToZoomLevel(
      {required double altitude,
      required double latitude,
      required double tilt}) {
    final distance = _clamp(
            altitude,
            AbstractZoomAltitudeConverter.MIN_ALTITUDE,
            AbstractZoomAltitudeConverter.MAX_ALTITUDE) /
        cosTiltFactor(tilt);
    return toNativeZoom(
        math.log(zoom0Altitude * cosLatitudeFactor(latitude) / distance) /
            math.ln2,
        latitude: latitude);
  }
}

class GroundScaleZoomAltitudeConverter
    extends WebMercatorZoomAltitudeConverter {
  const GroundScaleZoomAltitudeConverter({
    super.zoom0Altitude,
    required double baseZoomOffset,
  }) : super(zoomOffset: baseZoomOffset);

  @override
  double zoomOffsetAt(double latitude) =>
      zoomOffset + math.log(cosLatitudeFactor(latitude)) / math.ln2;
}
