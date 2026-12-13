import 'circle.dart';
import 'circle_entity.dart';
import 'circle_overlay_renderer_interface.dart';

abstract class AbstractCircleOverlayRenderer<A>
    extends CircleOverlayRendererInterface<A> {
  A? createCircle(CircleState state);
  A? updateCircleProperties(A? circle, CircleEntityInterface<A> current,
      CircleEntityInterface<A> prev);
  void removeCircle(CircleEntityInterface<A> entity);
  @override
  List<A?> onAdd(List<CircleAddParams> data) =>
      [for (final item in data) createCircle(item.state)];
  @override
  List<A?> onChange(List<CircleChangeParams<A>> data) => [
        for (final item in data)
          updateCircleProperties(item.prev.circle, item.current, item.prev)
      ];
  @override
  void onRemove(List<CircleEntityInterface<A>> data) {
    for (final item in data) removeCircle(item);
  }

  @override
  Future<void> onPostProcess() async {}
}
