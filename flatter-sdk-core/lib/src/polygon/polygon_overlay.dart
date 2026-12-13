import '../controller/map_view_controller_interface.dart';
import '../map/local_map_overlay_registry.dart';
import '../overlay_added_tracker.dart';
import '../overlay_collector.dart';
import '../overlay_state_maps.dart';
import 'polygon.dart';
import 'polygon_capable_interface.dart';

class PolygonOverlay implements MapOverlayInterface<PolygonState> {
  PolygonOverlay(this.flow);

  @override
  final OverlayStateFlow<PolygonState> flow;
  final _added = OverlayAddedTracker<PolygonState>((state) => state.onAdded);

  @override
  Future<void> render(Map<String, PolygonState> data,
      MapViewControllerInterface controller) async {
    if (controller is! PolygonCapableInterface) return;
    final capable = controller as PolygonCapableInterface;
    final states = data is OverlayStateList<PolygonState>
        ? data.states()
        : data.values.toList();
    await capable.compositionPolygons(states);
    await _added.synced(controller, states, capable.hasPolygon);
  }
}
