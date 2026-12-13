import '../controller/overlay_renderer_interface.dart';
import 'ground_image.dart';
import 'ground_image_entity.dart';

typedef GroundImageAddParams = OverlayAddParams<GroundImageState>;
typedef GroundImageChangeParams<ActualGroundImage>
    = OverlayChangeParams<GroundImageEntityInterface<ActualGroundImage>>;

abstract class GroundImageOverlayRendererInterface<ActualGroundImage>
    extends OverlayRendererInterface<ActualGroundImage, GroundImageState,
        GroundImageEntityInterface<ActualGroundImage>> {}
