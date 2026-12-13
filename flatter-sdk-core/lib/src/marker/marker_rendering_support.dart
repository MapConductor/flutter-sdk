import '../map/map_service_registry.dart';
import 'marker_event_controller_interface.dart';
import 'marker_overlay_renderer_interface.dart';
import 'marker_rendering_strategy_interface.dart';
import 'strategy_marker_controller.dart';

abstract class MarkerRenderingSupport<ActualMarker> {
  MarkerOverlayRendererInterface<ActualMarker> createMarkerRenderer(
      MarkerRenderingStrategyInterface<ActualMarker> strategy);
  MarkerEventControllerInterface<ActualMarker> createMarkerEventController(
      StrategyMarkerController<ActualMarker> controller,
      MarkerOverlayRendererInterface<ActualMarker> renderer);
  void registerMarkerEventController(
      MarkerEventControllerInterface<ActualMarker> controller);
  Stream<bool>? get mapLoadedState => null;
  void onMarkerRenderingReady() {}
}

final MarkerRenderingSupportKey =
    MapServiceKey<MarkerRenderingSupport<Object?>>();
