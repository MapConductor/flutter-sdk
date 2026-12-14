import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import '../google_map_type_alias.dart';
import 'google_map_polygon_overlay_renderer.dart';

/// android-sdk の `GoogleMapPolygonControllerInterface`。
typedef GoogleMapPolygonControllerInterface =
    OverlayControllerInterface<
      PolygonState,
      PolygonEntityInterface<GoogleMapActualPolygon>
    >;

class GoogleMapPolygonController
    extends PolygonController<GoogleMapActualPolygon> {
  GoogleMapPolygonController({
    PolygonManagerInterface<GoogleMapActualPolygon>? polygonManager,
    required GoogleMapPolygonOverlayRenderer renderer,
  }) : super(
         polygonManager:
             polygonManager ?? PolygonManager<GoogleMapActualPolygon>(),
         renderer: renderer,
       );
}
