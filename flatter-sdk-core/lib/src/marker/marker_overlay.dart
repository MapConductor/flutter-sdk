import '../controller/map_view_controller_interface.dart';
import '../map/local_map_overlay_registry.dart';
import '../overlay_added_tracker.dart';
import '../overlay_collector.dart';
import '../overlay_state_maps.dart';
import 'marker.dart';
import 'marker_capable_interface.dart';

class MarkerOverlay implements MapOverlayInterface<MarkerState> {
  MarkerOverlay(this.flow);

  @override
  final OverlayStateFlow<MarkerState> flow;
  final _added = OverlayAddedTracker<MarkerState>((state) => state.onAdded);

  @override
  Future<void> render(Map<String, MarkerState> data,
      MapViewControllerInterface controller) async {
    if (controller is! MarkerCapableInterface) return;
    final capable = controller as MarkerCapableInterface;
    final states = data is OverlayStateList<MarkerState>
        ? data.states()
        : data.values.toList();
    await capable.compositionMarkers(states);
    await _added.synced(controller, states, capable.hasMarker);
  }
}
