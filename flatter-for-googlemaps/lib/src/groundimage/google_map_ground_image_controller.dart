import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import '../google_map_type_alias.dart';
import 'google_map_ground_image_overlay_renderer.dart';

/// android-sdk の `GoogleMapGroundImageControllerInterface`。
typedef GoogleMapGroundImageControllerInterface =
    OverlayControllerInterface<
      GroundImageState,
      GroundImageEntityInterface<GoogleMapActualGroundImage>
    >;

class GoogleMapGroundImageController
    extends GroundImageController<GoogleMapActualGroundImage> {
  GoogleMapGroundImageController({
    GroundImageManagerInterface<GoogleMapActualGroundImage>? groundImageManager,
    required GoogleMapGroundImageOverlayRenderer renderer,
  }) : super(
         groundImageManager:
             groundImageManager ??
             GroundImageManager<GoogleMapActualGroundImage>(),
         renderer: renderer,
       );
}
