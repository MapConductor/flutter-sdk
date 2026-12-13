import '../controller/overlay_renderer_interface.dart';
import 'polyline.dart';
import 'polyline_entity.dart';

typedef PolylineAddParams = OverlayAddParams<PolylineState>;
typedef PolylineChangeParams<ActualPolyline>
    = OverlayChangeParams<PolylineEntityInterface<ActualPolyline>>;

abstract class PolylineOverlayRendererInterface<ActualPolyline>
    extends OverlayRendererInterface<ActualPolyline, PolylineState,
        PolylineEntityInterface<ActualPolyline>> {}
