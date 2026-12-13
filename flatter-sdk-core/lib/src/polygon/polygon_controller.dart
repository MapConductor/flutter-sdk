import '../controller/native_overlay_controller.dart';
import '../controller/overlay_hit_resolver.dart';
import '../controller/overlay_kind.dart';
import '../features/geo_point.dart';
import '../shapetile/tiled_shape_overlay_controller.dart';
import 'polygon.dart';
import 'polygon_tiler.dart';
import 'polygon_tile_set.dart';
import 'polygon_entity.dart';
import 'polygon_manager.dart';
import 'polygon_overlay_renderer_interface.dart';

class PolygonController<ActualPolygon> extends NativeOverlayController<
        PolygonState, PolygonEntityInterface<ActualPolygon>, ActualPolygon>
    with
        TiledShapeOverlayController<PolygonState,
            PolygonEntityInterface<ActualPolygon>, ActualPolygon> {
  PolygonController({required this.polygonManager, required this.renderer});

  final PolygonManagerInterface<ActualPolygon> polygonManager;
  final PolygonOverlayRendererInterface<ActualPolygon> renderer;

  @override
  PolygonOverlayRendererInterface<ActualPolygon> get nativeRenderer => renderer;

  PolygonTiler? tiler;

  @override
  PolygonTiler? get shapeTiler => tiler;

  @override
  bool canTileShape(PolygonState state) => PolygonTileSet.canTile(state);

  @override
  int zIndexOfShape(PolygonState state) => state.zIndex;

  @override
  PolygonEntityInterface<ActualPolygon> createTiledEntity(PolygonState state) =>
      PolygonEntity(state: state, polygon: null);

  @override
  final zIndex = 3;
  @override
  final kind = OverlayKind.Polygon;

  OnPolygonEventHandler? clickListener;

  void dispatchClick(PolygonEvent event) {
    event.state.onClick?.call(event);
    clickListener?.call(event);
  }

  @override
  void setClickListenerAny(Object? listener) =>
      clickListener = listener is OnPolygonEventHandler ? listener : null;

  @override
  PolygonEntityInterface<ActualPolygon>? find(GeoPointInterface position) =>
      polygonManager.find(position);

  @override
  OverlayHit? resolveTap(GeoPointInterface position) {
    final entity = find(position);
    if (entity == null) return null;
    return OverlayHit(
        kind,
        position,
        () => dispatchClick(
              PolygonEvent(state: entity.state, clicked: position),
            ));
  }

  @override
  Iterable<PolygonEntityInterface<ActualPolygon>> allEntities() =>
      polygonManager.allEntities();
  @override
  PolygonEntityInterface<ActualPolygon>? getEntity(String id) =>
      polygonManager.getEntity(id);
  @override
  void registerEntity(PolygonEntityInterface<ActualPolygon> entity) =>
      polygonManager.registerEntity(entity);
  @override
  void removeEntity(String id) => polygonManager.removeEntity(id);
  @override
  void clearEntities() => polygonManager.clear();
  @override
  PolygonState stateOf(PolygonEntityInterface<ActualPolygon> entity) =>
      entity.state;
  @override
  Object fingerprintOfState(PolygonState state) => state.fingerPrint();
  @override
  Object fingerprintOfEntity(PolygonEntityInterface<ActualPolygon> entity) =>
      entity.fingerPrint;
  @override
  ActualPolygon actualOf(PolygonEntityInterface<ActualPolygon> entity) =>
      entity.polygon as ActualPolygon;
  @override
  PolygonEntityInterface<ActualPolygon> createEntity(
          PolygonState state, ActualPolygon actual) =>
      PolygonEntity(state: state, polygon: actual);
}
