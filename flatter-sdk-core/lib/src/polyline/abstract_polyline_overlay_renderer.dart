import 'polyline.dart';
import 'polyline_entity.dart';
import 'polyline_overlay_renderer_interface.dart';

abstract class AbstractPolylineOverlayRenderer<ActualPolyline>
    extends PolylineOverlayRendererInterface<ActualPolyline> {
  ActualPolyline? createPolyline(PolylineState state);
  ActualPolyline? updatePolylineProperties(ActualPolyline? polyline, PolylineEntityInterface<ActualPolyline> current,
      PolylineEntityInterface<ActualPolyline> prev);
  void removePolyline(PolylineEntityInterface<ActualPolyline> entity);
  @override
  List<ActualPolyline?> onAdd(List<PolylineOverlayRendererInterfaceAddParamsInterface> data) =>
      [for (final item in data) createPolyline(item.state)];
  @override
  List<ActualPolyline?> onChange(List<PolylineOverlayRendererInterfaceChangeParamsInterface<ActualPolyline>> data) => [
        for (final item in data)
          updatePolylineProperties(item.prev.polyline, item.current, item.prev)
      ];
  @override
  void onRemove(List<PolylineEntityInterface<ActualPolyline>> data) {
    for (final item in data) removePolyline(item);
  }

  @override
  Future<void> onPostProcess() async {}
}
