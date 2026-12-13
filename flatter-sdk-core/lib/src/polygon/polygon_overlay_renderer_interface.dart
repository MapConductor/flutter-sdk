import 'dart:async';

import '../controller/overlay_renderer_interface.dart';
import 'polygon.dart';
import 'polygon_entity.dart';

typedef PolygonOverlayRendererInterfaceAddParamsInterface = OverlayAddParams<PolygonState>;
typedef PolygonOverlayRendererInterfaceChangeParamsInterface<ActualPolygon>
    = OverlayRendererInterfaceChangeParamsInterface<PolygonEntityInterface<ActualPolygon>>;

abstract class PolygonOverlayRendererInterface<ActualPolygon>
    extends OverlayRendererInterface<ActualPolygon, PolygonState,
        PolygonEntityInterface<ActualPolygon>> {
  @override
  FutureOr<List<ActualPolygon?>> onAdd(
      List<PolygonOverlayRendererInterfaceAddParamsInterface> data);

  @override
  FutureOr<List<ActualPolygon?>> onChange(
      List<PolygonOverlayRendererInterfaceChangeParamsInterface<ActualPolygon>> data);

  @override
  FutureOr<void> onRemove(List<PolygonEntityInterface<ActualPolygon>> data);
}
