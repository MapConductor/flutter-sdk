import 'raster_layer.dart';

abstract interface class RasterLayerCapableInterface {
  Future<void> compositionRasterLayers(List<RasterLayerState> data);
  Future<void> updateRasterLayer(RasterLayerState state);
  bool hasRasterLayer(RasterLayerState state);
}
