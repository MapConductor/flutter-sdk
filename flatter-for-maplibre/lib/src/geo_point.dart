import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

ml.LatLng mapLibreLatLng(GeoPointInterface point) =>
    ml.LatLng(point.latitude, point.longitude);

GeoPoint mapConductorPoint(ml.LatLng point) =>
    GeoPoint.fromLatLong(point.latitude, point.longitude);

extension MapLibreGeoPoint on GeoPointInterface {
  ml.LatLng toLatLng() => mapLibreLatLng(this);
}

extension MapLibreLatLng on ml.LatLng {
  GeoPoint toGeoPoint() => mapConductorPoint(this);
}
