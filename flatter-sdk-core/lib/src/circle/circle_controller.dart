import '../controller/native_overlay_controller.dart';
import '../controller/overlay_hit_resolver.dart';
import '../controller/overlay_kind.dart';
import '../features/geo_point.dart';
import '../shapetile/tiled_shape_overlay_controller.dart';
import 'circle.dart';
import 'circle_tile_geometry.dart' show effectiveZIndex;
import 'circle_tiler.dart';
import 'circle_tile_set.dart';
import 'circle_entity.dart';
import 'circle_manager.dart';
import 'circle_overlay_renderer_interface.dart';
import '../controller/on_camera_change_receiver_interface.dart';
import '../map/map_camera_position_base.dart';

class CircleController<ActualCircle> extends NativeOverlayController<
        CircleState, CircleEntityInterface<ActualCircle>, ActualCircle>
    with
        TiledShapeOverlayController<CircleState,
            CircleEntityInterface<ActualCircle>, ActualCircle>
    implements
        OnCameraChangeReceiverInterface {
  CircleController({required this.circleManager, required this.renderer});

  final CircleManagerInterface<ActualCircle> circleManager;
  final CircleOverlayRendererInterface<ActualCircle> renderer;

  @override
  CircleOverlayRendererInterface<ActualCircle> get nativeRenderer => renderer;

  CircleTiler? tiler;

  @override
  bool shareTiledSource(ShapeTilingSupport<CircleState>? source) =>
      circleManager.setTiledSource(source as CircleTiler?);
  @override
  bool hasNativeDrawing(CircleEntityInterface<ActualCircle> entity) =>
      entity.circle != null;

  @override
  CircleTiler? get shapeTiler => tiler;

  @override
  bool canTileShape(CircleState state) => CircleTileSet.canTile(state);

  @override
  int zIndexOfShape(CircleState state) => effectiveZIndex(state);

  @override
  CircleEntityInterface<ActualCircle> createTiledEntity(CircleState state) =>
      CircleEntity(state: state, circle: null);

  @override
  final zIndex = 4;
  @override
  final kind = OverlayKind.Circle;

  OnCircleEventHandler? clickListener;

  void dispatchClick(CircleEvent event) {
    event.state.onClick?.call(event);
    clickListener?.call(event);
  }

  @override
  void setClickListenerAny(Object? listener) =>
      clickListener = listener is OnCircleEventHandler ? listener : null;

  MapCameraPosition? _camera;
  @override
  void onCameraChanged(MapCameraPosition mapCameraPosition) =>
      _camera = mapCameraPosition;

  @override
  CircleEntityInterface<ActualCircle>? find(GeoPointInterface position) =>
      circleManager.find(position, cameraPosition: _camera);

  @override
  OverlayHit? resolveTap(GeoPointInterface position) {
    final entity = find(position);
    if (entity == null) return null;
    return OverlayHit(
        kind,
        position,
        () => dispatchClick(
              CircleEvent(state: entity.state, clicked: position),
            ));
  }

  @override
  Iterable<CircleEntityInterface<ActualCircle>> allEntities() =>
      circleManager.allEntities();
  @override
  Iterable<CircleEntityInterface<ActualCircle>> nativeEntities() =>
      circleManager.nativeEntities().where(isNativeEntity);
  @override
  CircleEntityInterface<ActualCircle>? getEntity(String id) =>
      circleManager.getEntity(id);
  @override
  void registerEntity(CircleEntityInterface<ActualCircle> entity) =>
      circleManager.registerEntity(entity);
  @override
  void removeEntity(String id) => circleManager.removeEntity(id);
  @override
  void clearEntities() => circleManager.clear();
  @override
  CircleState stateOf(CircleEntityInterface<ActualCircle> entity) =>
      entity.state;
  @override
  Object fingerprintOfState(CircleState state) => state.fingerPrint();
  @override
  Object fingerprintOfEntity(CircleEntityInterface<ActualCircle> entity) =>
      entity.fingerPrint;
  @override
  ActualCircle actualOf(CircleEntityInterface<ActualCircle> entity) =>
      entity.circle as ActualCircle;
  @override
  CircleEntityInterface<ActualCircle> createEntity(
          CircleState state, ActualCircle actual) =>
      CircleEntity(state: state, circle: actual);
}
