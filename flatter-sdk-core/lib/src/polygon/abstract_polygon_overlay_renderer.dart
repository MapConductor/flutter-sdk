import 'polygon.dart';
import 'polygon_entity.dart';
import 'polygon_overlay_renderer_interface.dart';

abstract class AbstractPolygonOverlayRenderer<ActualPolygon>
    extends PolygonOverlayRendererInterface<ActualPolygon> {
  ActualPolygon? createPolygon(PolygonState state);
  ActualPolygon? updatePolygonProperties(ActualPolygon? polygon, PolygonEntityInterface<ActualPolygon> current,
      PolygonEntityInterface<ActualPolygon> prev);
  void removePolygon(PolygonEntityInterface<ActualPolygon> entity);
  @override
  List<ActualPolygon?> onAdd(List<PolygonOverlayRendererInterfaceAddParamsInterface> data) =>
      [for (final item in data) createPolygon(item.state)];
  @override
  List<ActualPolygon?> onChange(List<PolygonOverlayRendererInterfaceChangeParamsInterface<ActualPolygon>> data) => [
        for (final item in data)
          updatePolygonProperties(item.prev.polygon, item.current, item.prev)
      ];
  @override
  void onRemove(List<PolygonEntityInterface<ActualPolygon>> data) {
    for (final item in data) removePolygon(item);
  }

  @override
  Future<void> onPostProcess() async {}
}
