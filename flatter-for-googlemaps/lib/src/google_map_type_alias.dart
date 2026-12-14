import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

/// android-sdk の `GoogleMapTypeAlias.kt`。
///
/// The plugin's objects are immutable values: an update hands the map a new
/// value with the same id, so entities keep the latest one.
typedef GoogleMapActualMarker = gm.Marker;

/// Using Polygon to support geodesic circles (as android-sdk does).
typedef GoogleMapActualCircle = gm.Polygon;
typedef GoogleMapActualPolyline = gm.Polyline;
typedef GoogleMapActualPolygon = gm.Polygon;
typedef GoogleMapActualGroundImage = gm.GroundOverlay;
typedef GoogleMapActualRasterLayer = gm.TileOverlay;
