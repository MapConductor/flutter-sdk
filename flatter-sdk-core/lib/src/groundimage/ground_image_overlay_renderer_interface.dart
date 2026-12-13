import 'dart:async';

import '../controller/overlay_renderer_interface.dart';
import 'ground_image.dart';
import 'ground_image_entity.dart';

typedef GroundImageOverlayRendererInterfaceAddParamsInterface = OverlayAddParams<GroundImageState>;
typedef GroundImageOverlayRendererInterfaceChangeParamsInterface<ActualGroundImage>
    = OverlayRendererInterfaceChangeParamsInterface<GroundImageEntityInterface<ActualGroundImage>>;

abstract class GroundImageOverlayRendererInterface<ActualGroundImage>
    extends OverlayRendererInterface<ActualGroundImage, GroundImageState,
        GroundImageEntityInterface<ActualGroundImage>> {
  @override
  FutureOr<List<ActualGroundImage?>> onAdd(
      List<GroundImageOverlayRendererInterfaceAddParamsInterface> data);

  @override
  FutureOr<List<ActualGroundImage?>> onChange(
      List<GroundImageOverlayRendererInterfaceChangeParamsInterface<ActualGroundImage>> data);

  @override
  FutureOr<void> onRemove(List<GroundImageEntityInterface<ActualGroundImage>> data);
}
