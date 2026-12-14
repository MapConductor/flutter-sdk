import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import '../google_map_type_alias.dart';
import 'google_map_circle_overlay_renderer.dart';

/// android-sdk の `GoogleMapCircleControllerInterface`。
typedef GoogleMapCircleControllerInterface =
    OverlayControllerInterface<
      CircleState,
      CircleEntityInterface<GoogleMapActualCircle>
    >;

class GoogleMapCircleController
    extends CircleController<GoogleMapActualCircle> {
  GoogleMapCircleController({
    CircleManagerInterface<GoogleMapActualCircle>? circleManager,
    required GoogleMapCircleOverlayRenderer renderer,
  }) : super(
         circleManager: circleManager ?? CircleManager<GoogleMapActualCircle>(),
         renderer: renderer,
       );
}
