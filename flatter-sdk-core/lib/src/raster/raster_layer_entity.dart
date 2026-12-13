import 'raster_layer.dart';

abstract interface class RasterLayerEntityInterface<ActualLayer> {
  ActualLayer get layer;
  RasterLayerState get state;
  RasterLayerFingerPrint get fingerPrint;
}

class RasterLayerEntity<ActualLayer>
    implements RasterLayerEntityInterface<ActualLayer> {
  RasterLayerEntity({required this.layer, required this.state})
      : fingerPrint = state.fingerPrint();

  @override
  final ActualLayer layer;
  @override
  final RasterLayerState state;
  @override
  final RasterLayerFingerPrint fingerPrint;
}
