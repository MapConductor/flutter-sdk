import 'dart:async';

import '../controller/overlay_renderer_interface.dart';
import 'polyline.dart';
import 'polyline_entity.dart';

typedef PolylineOverlayRendererInterfaceAddParamsInterface = OverlayAddParams<PolylineState>;
typedef PolylineOverlayRendererInterfaceChangeParamsInterface<ActualPolyline>
    = OverlayRendererInterfaceChangeParamsInterface<PolylineEntityInterface<ActualPolyline>>;

abstract class PolylineOverlayRendererInterface<ActualPolyline>
    extends OverlayRendererInterface<ActualPolyline, PolylineState,
        PolylineEntityInterface<ActualPolyline>> {
  @override
  FutureOr<List<ActualPolyline?>> onAdd(
      List<PolylineOverlayRendererInterfaceAddParamsInterface> data);

  @override
  FutureOr<List<ActualPolyline?>> onChange(
      List<PolylineOverlayRendererInterfaceChangeParamsInterface<ActualPolyline>> data);

  @override
  FutureOr<void> onRemove(List<PolylineEntityInterface<ActualPolyline>> data);
}
