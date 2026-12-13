import 'polyline.dart';
import 'polyline_entity.dart';
import 'polyline_overlay_renderer_interface.dart';

abstract class AbstractPolylineOverlayRenderer<A>
    extends PolylineOverlayRendererInterface<A> {
  A? createPolyline(PolylineState state);
  A? updatePolylineProperties(A? polyline, PolylineEntityInterface<A> current,
      PolylineEntityInterface<A> prev);
  void removePolyline(PolylineEntityInterface<A> entity);
  @override
  List<A?> onAdd(List<PolylineAddParams> data) =>
      [for (final item in data) createPolyline(item.state)];
  @override
  List<A?> onChange(List<PolylineChangeParams<A>> data) => [
        for (final item in data)
          updatePolylineProperties(item.prev.polyline, item.current, item.prev)
      ];
  @override
  void onRemove(List<PolylineEntityInterface<A>> data) {
    for (final item in data) removePolyline(item);
  }

  @override
  Future<void> onPostProcess() async {}
}
