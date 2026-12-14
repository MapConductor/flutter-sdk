import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

/// android-sdk の `GeoPoint.toLatLng()`。
gm.LatLng googleLatLng(GeoPointInterface point) =>
    gm.LatLng(point.latitude, point.longitude);

/// android-sdk の `LatLng.toGeoPoint()`。
GeoPoint mapConductorPoint(gm.LatLng point) =>
    GeoPoint.fromLatLong(point.latitude, point.longitude);

extension GoogleMapGeoPoint on GeoPointInterface {
  gm.LatLng toLatLng() => googleLatLng(this);
}

extension GoogleMapLatLng on gm.LatLng {
  GeoPoint toGeoPoint() => mapConductorPoint(this);
}
