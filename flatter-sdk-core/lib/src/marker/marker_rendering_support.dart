import '../map/map_service_registry.dart';
import 'marker_event_controller_interface.dart';
import 'marker_overlay_renderer_interface.dart';
import 'marker_rendering_strategy_interface.dart';
import 'strategy_marker_controller.dart';

/// Map-scoped capability used by marker-clustering (and other
/// marker-rendering plugins) to create per-group renderers/controllers
/// without requiring the map controller itself to implement plugin
/// interfaces.
abstract class MarkerRenderingSupport<ActualMarker> {
  MarkerOverlayRendererInterface<ActualMarker> createMarkerRenderer(
      MarkerRenderingStrategyInterface<ActualMarker> strategy);
  MarkerEventControllerInterface<ActualMarker> createMarkerEventController(
      StrategyMarkerController<ActualMarker> controller,
      MarkerOverlayRendererInterface<ActualMarker> renderer);
  void registerMarkerEventController(
      MarkerEventControllerInterface<ActualMarker> controller);

  /// Undoes [registerMarkerEventController] and takes the group's layers off
  /// the map. A Dart addition: a Flutter group leaves the map content when a
  /// rebuild stops declaring it, and its layers have to go with it.
  void unregisterMarkerEventController(
      MarkerEventControllerInterface<ActualMarker> controller) {}

  Stream<bool>? get mapLoadedState => null;
  void onMarkerRenderingReady() {}

  /// Calls [block] with this support typed by its own `ActualMarker`.
  ///
  /// The registry hands out `MarkerRenderingSupport<Object?>`; Kotlin casts
  /// that to `MarkerRenderingSupport<Any>` unchecked, which Dart's reified
  /// generics would reject as soon as a strategy typed `Object?` reached a
  /// renderer typed by the provider's marker. This lets the caller build its
  /// strategy and controller with the provider's type instead.
  R withActualMarker<R>(
          R Function<A>(MarkerRenderingSupport<A> support) block) =>
      block<ActualMarker>(this);
}

/// Registry key used to look up [MarkerRenderingSupport] from a map's
/// service registry.
final MarkerRenderingSupportKey =
    MapServiceKey<MarkerRenderingSupport<Object?>>();
