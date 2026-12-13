import '../controller/base_map_view_controller.dart';
import '../controller/map_view_controller_interface.dart';
import '../controller/overlay_kind.dart';
import '../map/local_map_overlay_registry.dart';
import '../overlay_added_tracker.dart';
import '../overlay_collector.dart';
import '../overlay_state_maps.dart';
import 'circle.dart';
import 'circle_capable_interface.dart';
import 'circle_controller.dart';
import 'circle_tiling_options.dart';

class CircleOverlay implements MapOverlayInterface<CircleState> {
  CircleOverlay(this.flow, {this.tilingOptions});

  final CircleTilingOptions? Function()? tilingOptions;

  @override
  final OverlayStateFlow<CircleState> flow;
  final _added = OverlayAddedTracker<CircleState>((state) => state.onAdded);

  @override
  Future<void> render(Map<String, CircleState> data,
      MapViewControllerInterface controller) async {
    if (controller is! CircleCapableInterface) return;
    final options = tilingOptions?.call();
    if (options != null && controller is BaseMapViewController) {
      for (final entry in controller
          .overlayControllersOf(OverlayKind.Circle)
          .whereType<CircleController<Object?>>()) {
        final tiler = entry.tiler;
        if (tiler != null) tiler.options = options;
      }
    }
    final capable = controller as CircleCapableInterface;
    final states = data is OverlayStateList<CircleState>
        ? data.states()
        : data.values.toList();
    await capable.compositionCircles(states);
    await _added.synced(controller, states, capable.hasCircle);
  }
}
