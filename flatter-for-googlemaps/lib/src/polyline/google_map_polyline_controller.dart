import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import '../google_map_type_alias.dart';
import 'google_map_polyline_overlay_renderer.dart';

/// android-sdk の `GoogleMapPolylineControllerInterface`。
typedef GoogleMapPolylineControllerInterface =
    OverlayControllerInterface<
      PolylineState,
      PolylineEntityInterface<GoogleMapActualPolyline>
    >;

class GoogleMapPolylineController
    extends PolylineController<GoogleMapActualPolyline> {
  GoogleMapPolylineController({
    PolylineManagerInterface<GoogleMapActualPolyline>? polylineManager,
    required GoogleMapPolylineOverlayRenderer renderer,
  }) : super(
         polylineManager:
             polylineManager ?? PolylineManager<GoogleMapActualPolyline>(),
         renderer: renderer,
       );
}
