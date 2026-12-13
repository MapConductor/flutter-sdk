import '../raster/raster_layer.dart';

/// Manages the marker tile raster layer from a marker controller, decoupling
/// it from the raster layer controller (Kotlin `fun interface`).
class MarkerTileRasterLayerCallback {
  const MarkerTileRasterLayerCallback(this._onRasterLayerUpdate);

  final Future<void> Function(RasterLayerState? state) _onRasterLayerUpdate;

  /// Called when the marker tile raster layer needs to be added, updated, or
  /// removed. [state] is the layer to add or update, or null to remove.
  Future<void> onRasterLayerUpdate(RasterLayerState? state) =>
      _onRasterLayerUpdate(state);
}
