import 'ground_image.dart';
import 'ground_image_entity.dart';
import 'ground_image_overlay_renderer_interface.dart';

abstract class AbstractGroundImageOverlayRenderer<A>
    extends GroundImageOverlayRendererInterface<A> {
  A? createGroundImage(GroundImageState state);
  A? updateGroundImageProperties(
      A groundImage,
      GroundImageEntityInterface<A> current,
      GroundImageEntityInterface<A> prev);
  void removeGroundImage(GroundImageEntityInterface<A> entity);
  @override
  List<A?> onAdd(List<GroundImageAddParams> data) =>
      [for (final item in data) createGroundImage(item.state)];
  @override
  List<A?> onChange(List<GroundImageChangeParams<A>> data) => [
        for (final item in data)
          updateGroundImageProperties(
              item.prev.groundImage, item.current, item.prev)
      ];
  @override
  void onRemove(List<GroundImageEntityInterface<A>> data) {
    for (final item in data) removeGroundImage(item);
  }

  @override
  Future<void> onPostProcess() async {}
}
