import 'circle.dart';
import 'circle_entity.dart';
import 'circle_overlay_renderer_interface.dart';

abstract class AbstractCircleOverlayRenderer<ActualCircle>
    extends CircleOverlayRendererInterface<ActualCircle> {
  ActualCircle? createCircle(CircleState state);
  ActualCircle? updateCircleProperties(ActualCircle? circle, CircleEntityInterface<ActualCircle> current,
      CircleEntityInterface<ActualCircle> prev);
  void removeCircle(CircleEntityInterface<ActualCircle> entity);
  @override
  List<ActualCircle?> onAdd(List<CircleOverlayRendererInterfaceAddParamsInterface> data) =>
      [for (final item in data) createCircle(item.state)];
  @override
  List<ActualCircle?> onChange(List<CircleOverlayRendererInterfaceChangeParamsInterface<ActualCircle>> data) => [
        for (final item in data)
          updateCircleProperties(item.prev.circle, item.current, item.prev)
      ];
  @override
  void onRemove(List<CircleEntityInterface<ActualCircle>> data) {
    for (final item in data) removeCircle(item);
  }

  @override
  Future<void> onPostProcess() async {}
}
