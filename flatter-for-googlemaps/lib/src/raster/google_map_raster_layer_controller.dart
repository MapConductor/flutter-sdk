import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import '../google_map_type_alias.dart';
import 'google_map_raster_layer_overlay_renderer.dart';

/// android-sdk の `GoogleMapRasterLayerControllerInterface`。
typedef GoogleMapRasterLayerControllerInterface =
    OverlayControllerInterface<
      RasterLayerState,
      RasterLayerEntityInterface<GoogleMapActualRasterLayer>
    >;

/// android-sdk の `GoogleMapRasterLayerController`。
///
/// Headers need no shared rule set here (unlike MapLibre's process-wide HTTP
/// hook): every tile is fetched by the layer's own provider with that
/// layer's `userAgent` and `extraHeaders`, as android-sdk's OkHttp request
/// does.
class GoogleMapRasterLayerController
    extends RasterLayerController<GoogleMapActualRasterLayer> {
  GoogleMapRasterLayerController({
    RasterLayerManagerInterface<GoogleMapActualRasterLayer>? rasterLayerManager,
    required GoogleMapRasterLayerOverlayRenderer renderer,
  }) : _tileRenderer = renderer,
       super(
         rasterLayerManager:
             rasterLayerManager ??
             RasterLayerManager<GoogleMapActualRasterLayer>(),
         renderer: renderer,
       );

  final GoogleMapRasterLayerOverlayRenderer _tileRenderer;

  @override
  void onCameraChanged(MapCameraPosition mapCameraPosition) =>
      _tileRenderer.updateLocalZoom(mapCameraPosition.zoom);

  void onCameraIdle() => _tileRenderer.refreshLocalTilesAfterZoom();

  @override
  void destroy() {
    _tileRenderer.removeAllLayers();
    super.destroy();
  }
}
