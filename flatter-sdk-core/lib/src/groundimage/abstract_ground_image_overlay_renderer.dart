import 'ground_image.dart';
import 'ground_image_entity.dart';
import 'ground_image_overlay_renderer_interface.dart';

abstract class AbstractGroundImageOverlayRenderer<ActualGroundImage>
    extends GroundImageOverlayRendererInterface<ActualGroundImage> {
  ActualGroundImage? createGroundImage(GroundImageState state);
  ActualGroundImage? updateGroundImageProperties(
      ActualGroundImage groundImage,
      GroundImageEntityInterface<ActualGroundImage> current,
      GroundImageEntityInterface<ActualGroundImage> prev);
  void removeGroundImage(GroundImageEntityInterface<ActualGroundImage> entity);
  @override
  List<ActualGroundImage?> onAdd(List<GroundImageOverlayRendererInterfaceAddParamsInterface> data) =>
      [for (final item in data) createGroundImage(item.state)];
  @override
  List<ActualGroundImage?> onChange(List<GroundImageOverlayRendererInterfaceChangeParamsInterface<ActualGroundImage>> data) => [
        for (final item in data)
          updateGroundImageProperties(
              item.prev.groundImage, item.current, item.prev)
      ];
  @override
  void onRemove(List<GroundImageEntityInterface<ActualGroundImage>> data) {
    for (final item in data) removeGroundImage(item);
  }

  @override
  Future<void> onPostProcess() async {}
}
