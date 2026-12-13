import '../controller/base_map_view_controller.dart';
import '../controller/map_view_controller_interface.dart';
import '../controller/overlay_kind.dart';
import '../map/local_map_overlay_registry.dart';
import '../overlay_added_tracker.dart';
import '../overlay_collector.dart';
import '../overlay_state_maps.dart';
import 'polyline.dart';
import 'polyline_capable_interface.dart';
import 'polyline_controller.dart';
import 'polyline_tiling_options.dart';

class PolylineOverlay implements MapOverlayInterface<PolylineState> {
  PolylineOverlay(this.flow, {this.tilingOptions});

  final PolylineTilingOptions? Function()? tilingOptions;

  @override
  final OverlayStateFlow<PolylineState> flow;
  final _added = OverlayAddedTracker<PolylineState>((state) => state.onAdded);

  @override
  Future<void> render(Map<String, PolylineState> data,
      MapViewControllerInterface controller) async {
    if (controller is! PolylineCapableInterface) return;
    final options = tilingOptions?.call();
    if (options != null && controller is BaseMapViewController) {
      for (final entry in controller
          .overlayControllersOf(OverlayKind.Polyline)
          .whereType<PolylineController<Object?>>()) {
        final tiler = entry.tiler;
        if (tiler != null) tiler.options = options;
      }
    }
    final capable = controller as PolylineCapableInterface;
    final states = data is OverlayStateList<PolylineState>
        ? data.states()
        : data.values.toList();
    await capable.compositionPolylines(states);
    await _added.synced(controller, states, capable.hasPolyline);
  }
}
