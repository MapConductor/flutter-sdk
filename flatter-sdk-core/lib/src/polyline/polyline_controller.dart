import '../controller/native_overlay_controller.dart';
import '../controller/overlay_hit_resolver.dart';
import '../controller/overlay_kind.dart';
import '../features/geo_point.dart';
import '../shapetile/tiled_shape_overlay_controller.dart';
import 'polyline.dart';
import 'polyline_tiler.dart';
import 'polyline_tile_set.dart';
import 'polyline_entity.dart';
import 'polyline_manager.dart';
import 'polyline_overlay_renderer_interface.dart';
import '../controller/on_camera_change_receiver_interface.dart';
import '../map/map_camera_position_base.dart';

class PolylineController<ActualPolyline> extends NativeOverlayController<
        PolylineState, PolylineEntityInterface<ActualPolyline>, ActualPolyline>
    with
        TiledShapeOverlayController<PolylineState,
            PolylineEntityInterface<ActualPolyline>, ActualPolyline>
    implements
        OnCameraChangeReceiverInterface {
  PolylineController({required this.polylineManager, required this.renderer});

  final PolylineManagerInterface<ActualPolyline> polylineManager;
  final PolylineOverlayRendererInterface<ActualPolyline> renderer;

  @override
  PolylineOverlayRendererInterface<ActualPolyline> get nativeRenderer =>
      renderer;

  PolylineTiler? tiler;

  @override
  PolylineTiler? get shapeTiler => tiler;

  @override
  bool canTileShape(PolylineState state) => PolylineTileSet.canTile(state);

  @override
  int zIndexOfShape(PolylineState state) => state.zIndex;

  @override
  PolylineEntityInterface<ActualPolyline> createTiledEntity(
          PolylineState state) =>
      PolylineEntity(state: state, polyline: null);

  @override
  final zIndex = 5;
  @override
  final kind = OverlayKind.Polyline;

  OnPolylineEventHandler? clickListener;

  void dispatchClick(PolylineEvent event) {
    event.state.onClick?.call(event);
    clickListener?.call(event);
  }

  @override
  void setClickListenerAny(Object? listener) =>
      clickListener = listener is OnPolylineEventHandler ? listener : null;

  MapCameraPosition? _camera;
  @override
  void onCameraChanged(MapCameraPosition mapCameraPosition) =>
      _camera = mapCameraPosition;

  PolylineHitResult<ActualPolyline>? findWithClosestPoint(
          GeoPointInterface position) =>
      polylineManager.find(position, cameraPosition: _camera);

  @override
  PolylineEntityInterface<ActualPolyline>? find(GeoPointInterface position) =>
      findWithClosestPoint(position)?.entity;

  @override
  OverlayHit? resolveTap(GeoPointInterface position) {
    final hit = findWithClosestPoint(position);
    if (hit == null) return null;
    return OverlayHit(
        kind,
        hit.closestPoint,
        () => dispatchClick(
              PolylineEvent(state: hit.entity.state, clicked: hit.closestPoint),
            ));
  }

  @override
  Iterable<PolylineEntityInterface<ActualPolyline>> allEntities() =>
      polylineManager.allEntities();
  @override
  PolylineEntityInterface<ActualPolyline>? getEntity(String id) =>
      polylineManager.getEntity(id);
  @override
  void registerEntity(PolylineEntityInterface<ActualPolyline> entity) =>
      polylineManager.registerEntity(entity);
  @override
  void removeEntity(String id) => polylineManager.removeEntity(id);
  @override
  void clearEntities() => polylineManager.clear();
  @override
  PolylineState stateOf(PolylineEntityInterface<ActualPolyline> entity) =>
      entity.state;
  @override
  Object fingerprintOfState(PolylineState state) => state.fingerPrint();
  @override
  Object fingerprintOfEntity(PolylineEntityInterface<ActualPolyline> entity) =>
      entity.fingerPrint;
  @override
  ActualPolyline actualOf(PolylineEntityInterface<ActualPolyline> entity) =>
      entity.polyline as ActualPolyline;
  @override
  PolylineEntityInterface<ActualPolyline> createEntity(
          PolylineState state, ActualPolyline actual) =>
      PolylineEntity(state: state, polyline: actual);
}
