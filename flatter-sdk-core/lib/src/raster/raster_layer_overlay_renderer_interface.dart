import '../controller/overlay_renderer_interface.dart';
import 'raster_layer.dart';
import 'raster_layer_entity.dart';
import 'dart:async';
import '../map/map_camera_position_base.dart';

typedef RasterLayerOverlayRendererInterfaceAddParamsInterface = OverlayAddParams<RasterLayerState>;
typedef RasterLayerOverlayRendererInterfaceChangeParamsInterface<ActualLayer>
    = OverlayRendererInterfaceChangeParamsInterface<RasterLayerEntityInterface<ActualLayer>>;

abstract class RasterLayerOverlayRendererInterface<ActualLayer>
    extends OverlayRendererInterface<ActualLayer, RasterLayerState,
        RasterLayerEntityInterface<ActualLayer>> {
  @override
  FutureOr<List<ActualLayer?>> onAdd(
      List<RasterLayerOverlayRendererInterfaceAddParamsInterface> data);

  @override
  FutureOr<List<ActualLayer?>> onChange(
      List<RasterLayerOverlayRendererInterfaceChangeParamsInterface<ActualLayer>> data);

  @override
  FutureOr<void> onRemove(List<RasterLayerEntityInterface<ActualLayer>> data);

  FutureOr<void> onCameraChanged(MapCameraPosition mapCameraPosition) {}
}
