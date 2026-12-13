import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'geo_point.dart';

extension MapLibreGeoRectBounds on GeoRectBounds {
  ml.LatLngBounds? toLatLngBounds() {
    final sw = southWest, ne = northEast;
    if (sw == null || ne == null) return null;
    return ml.LatLngBounds(southwest: sw.toLatLng(), northeast: ne.toLatLng());
  }
}

extension MapLibreLatLngBounds on ml.LatLngBounds {
  GeoRectBounds toGeoRectBounds() => GeoRectBounds(
    southWest: southwest.toGeoPoint(),
    northEast: northeast.toGeoPoint(),
  );
}
