import 'polygon.dart';
import 'polygon_entity.dart';
import 'polygon_overlay_renderer_interface.dart';

abstract class AbstractPolygonOverlayRenderer<A>
    extends PolygonOverlayRendererInterface<A> {
  A? createPolygon(PolygonState state);
  A? updatePolygonProperties(A? polygon, PolygonEntityInterface<A> current,
      PolygonEntityInterface<A> prev);
  void removePolygon(PolygonEntityInterface<A> entity);
  @override
  List<A?> onAdd(List<PolygonAddParams> data) =>
      [for (final item in data) createPolygon(item.state)];
  @override
  List<A?> onChange(List<PolygonChangeParams<A>> data) => [
        for (final item in data)
          updatePolygonProperties(item.prev.polygon, item.current, item.prev)
      ];
  @override
  void onRemove(List<PolygonEntityInterface<A>> data) {
    for (final item in data) removePolygon(item);
  }

  @override
  Future<void> onPostProcess() async {}
}
