import '../controller/overlay_renderer_interface.dart';
import 'raster_layer.dart';
import 'raster_layer_entity.dart';
import 'dart:async';
import '../map/map_camera_position_base.dart';

typedef RasterLayerAddParams = OverlayAddParams<RasterLayerState>;
typedef RasterLayerChangeParams<ActualLayer>
    = OverlayChangeParams<RasterLayerEntityInterface<ActualLayer>>;

abstract class RasterLayerOverlayRendererInterface<ActualLayer>
    extends OverlayRendererInterface<ActualLayer, RasterLayerState,
        RasterLayerEntityInterface<ActualLayer>> {
  FutureOr<void> onCameraChanged(MapCameraPosition mapCameraPosition) {}
}
