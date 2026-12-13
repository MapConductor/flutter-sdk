import '../features/geo_rect_bounds.dart';
import '../map/camera_restriction.dart';
import '../map/map_camera_position_base.dart';
import '../map/map_ui_settings.dart';
import '../map/map_view_holder_interface.dart';
import 'overlay_controller_interface.dart';

abstract class MapViewControllerInterface {
  MapViewHolderInterface<Object?, Object?> get holder;

  Future<void> clearOverlays();
  void moveCamera(MapCameraPosition position);
  void setCameraRestriction(CameraRestriction? restriction) {}
  void applyUISettings(MapUISettings settings) {}
  void animateCamera(MapCameraPosition position, int duration);
  void fitBounds(GeoRectBounds bounds, int padding);
  void registerOverlayController(
      OverlayControllerInterface<Object?, Object?> controller);
  void destroy();
}
