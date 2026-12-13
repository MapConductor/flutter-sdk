import 'dart:async';

import '../controller/overlay_renderer_interface.dart';
import 'circle.dart';
import 'circle_entity.dart';

typedef CircleOverlayRendererInterfaceAddParamsInterface = OverlayAddParams<CircleState>;
typedef CircleOverlayRendererInterfaceChangeParamsInterface<ActualCircle>
    = OverlayRendererInterfaceChangeParamsInterface<CircleEntityInterface<ActualCircle>>;

abstract class CircleOverlayRendererInterface<ActualCircle>
    extends OverlayRendererInterface<ActualCircle, CircleState,
        CircleEntityInterface<ActualCircle>> {
  @override
  FutureOr<List<ActualCircle?>> onAdd(
      List<CircleOverlayRendererInterfaceAddParamsInterface> data);

  @override
  FutureOr<List<ActualCircle?>> onChange(
      List<CircleOverlayRendererInterfaceChangeParamsInterface<ActualCircle>> data);

  @override
  FutureOr<void> onRemove(List<CircleEntityInterface<ActualCircle>> data);
}
