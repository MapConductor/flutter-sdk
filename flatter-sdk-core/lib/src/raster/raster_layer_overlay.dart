import '../controller/map_view_controller_interface.dart';
import '../map/local_map_overlay_registry.dart';
import '../overlay_added_tracker.dart';
import '../overlay_collector.dart';
import '../overlay_state_maps.dart';
import 'raster_layer.dart';
import 'raster_layer_capable_interface.dart';

class RasterLayerOverlay implements MapOverlayInterface<RasterLayerState> {
  RasterLayerOverlay(this.flow);

  @override
  final OverlayStateFlow<RasterLayerState> flow;
  final _added =
      OverlayAddedTracker<RasterLayerState>((state) => state.onAdded);

  @override
  Future<void> render(Map<String, RasterLayerState> data,
      MapViewControllerInterface controller) async {
    if (controller is! RasterLayerCapableInterface) return;
    final capable = controller as RasterLayerCapableInterface;
    final states = data is OverlayStateList<RasterLayerState>
        ? data.states()
        : data.values.toList();
    await capable.compositionRasterLayers(states);
    await _added.synced(controller, states, capable.hasRasterLayer);
  }
}
