import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import '../maplibre_shape_overlay_renderer.dart' show MapLibreActualGroundImage;
import 'maplibre_ground_image_overlay_renderer.dart';

class MapLibreGroundImageController
    extends GroundImageController<MapLibreActualGroundImage> {
  MapLibreGroundImageController({
    required MapLibreGroundImageOverlayRenderer renderer,
  }) : super(
         groundImageManager: GroundImageManager<MapLibreActualGroundImage>(),
         renderer: renderer,
       );
}
