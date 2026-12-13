import '../controller/overlay_renderer_interface.dart';
import 'polygon.dart';
import 'polygon_entity.dart';

typedef PolygonAddParams = OverlayAddParams<PolygonState>;
typedef PolygonChangeParams<ActualPolygon>
    = OverlayChangeParams<PolygonEntityInterface<ActualPolygon>>;

abstract class PolygonOverlayRendererInterface<ActualPolygon>
    extends OverlayRendererInterface<ActualPolygon, PolygonState,
        PolygonEntityInterface<ActualPolygon>> {}
