import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

import 'geo_point.dart';

extension GoogleMapGeoRectBounds on GeoRectBounds {
  /// android-sdk の `GeoRectBounds.toLatLngBounds()`。
  gm.LatLngBounds? toLatLngBounds() {
    final sw = southWest, ne = northEast;
    if (sw == null || ne == null) return null;
    return gm.LatLngBounds(southwest: sw.toLatLng(), northeast: ne.toLatLng());
  }
}

extension GoogleMapLatLngBounds on gm.LatLngBounds {
  /// android-sdk の `LatLngBounds.toGeoRectBounds()`。
  GeoRectBounds toGeoRectBounds() => GeoRectBounds(
    southWest: southwest.toGeoPoint(),
    northEast: northeast.toGeoPoint(),
  );
}
