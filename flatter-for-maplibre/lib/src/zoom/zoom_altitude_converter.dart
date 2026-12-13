import 'package:flatter_sdk_core/flatter_sdk_core.dart';

class ZoomAltitudeConverter extends WebMercatorZoomAltitudeConverter {
  static const MAPLIBRE_TO_GOOGLE_ZOOM_OFFSET = 1.0;
  const ZoomAltitudeConverter({super.zoom0Altitude})
    : super(zoomOffset: MAPLIBRE_TO_GOOGLE_ZOOM_OFFSET);
  static double maplibreZoomToGoogleZoom(double maplibreZoom) =>
      const ZoomAltitudeConverter().toUnifiedZoom(maplibreZoom);
  static double googleZoomToMaplibreZoom(double googleZoom) =>
      const ZoomAltitudeConverter().toNativeZoom(googleZoom);
}
