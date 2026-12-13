import '../features/geo_rect_bounds.dart';
import '../mutex.dart';
import 'marker.dart';
import 'marker_icon.dart';
import 'marker_overlay_renderer_interface.dart';
import 'marker_rendering_strategy_interface.dart';

abstract class AbstractMarkerRenderingStrategy<ActualMarker>
    implements MarkerRenderingStrategyInterface<ActualMarker> {
  AbstractMarkerRenderingStrategy({required MarkerIconInterface defaultIcon})
      : defaultMarkerIcon = defaultIcon.toBitmapIcon();

  final semaphore = Mutex();
  final BitmapIcon defaultMarkerIcon;

  @override
  void clear() => markerManager.clear();

  @override
  Future<bool> onAdd(List<MarkerState> data, GeoRectBounds viewport,
          MarkerOverlayRendererInterface<ActualMarker> renderer) async =>
      false;

  @override
  Future<bool> onUpdate(MarkerState state, GeoRectBounds viewport,
          MarkerOverlayRendererInterface<ActualMarker> renderer) async =>
      false;
}
