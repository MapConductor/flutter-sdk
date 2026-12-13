import '../controller/overlay_renderer_interface.dart';
import 'circle.dart';
import 'circle_entity.dart';

typedef CircleAddParams = OverlayAddParams<CircleState>;
typedef CircleChangeParams<ActualCircle>
    = OverlayChangeParams<CircleEntityInterface<ActualCircle>>;

abstract class CircleOverlayRendererInterface<ActualCircle>
    extends OverlayRendererInterface<ActualCircle, CircleState,
        CircleEntityInterface<ActualCircle>> {}
