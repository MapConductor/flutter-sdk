import '../controller/map_view_controller_interface.dart';
import '../map/local_map_overlay_registry.dart';
import '../overlay_added_tracker.dart';
import '../overlay_collector.dart';
import '../overlay_state_maps.dart';
import 'ground_image.dart';
import 'ground_image_capable_interface.dart';

class GroundImageOverlay implements MapOverlayInterface<GroundImageState> {
  GroundImageOverlay(this.flow);

  @override
  final OverlayStateFlow<GroundImageState> flow;
  final _added =
      OverlayAddedTracker<GroundImageState>((state) => state.onAdded);

  @override
  Future<void> render(Map<String, GroundImageState> data,
      MapViewControllerInterface controller) async {
    if (controller is! GroundImageCapableInterface) return;
    final capable = controller as GroundImageCapableInterface;
    final states = data is OverlayStateList<GroundImageState>
        ? data.states()
        : data.values.toList();
    await capable.compositionGroundImages(states);
    await _added.synced(controller, states, capable.hasGroundImage);
  }
}
