import '../features/geo_rect_bounds.dart';
import '../map/map_camera_position_base.dart';
import 'marker.dart';
import 'marker_manager.dart';
import 'marker_overlay_renderer_interface.dart';

abstract interface class MarkerRenderingStrategyInterface<ActualMarker> {
  MarkerManager<ActualMarker> get markerManager;
  void clear();
  Future<bool> onAdd(List<MarkerState> data, GeoRectBounds viewport,
      MarkerOverlayRendererInterface<ActualMarker> renderer);
  Future<bool> onUpdate(MarkerState state, GeoRectBounds viewport,
      MarkerOverlayRendererInterface<ActualMarker> renderer);
  Future<void> onCameraChanged(MapCameraPosition cameraPosition,
      MarkerOverlayRendererInterface<ActualMarker> renderer);
}
