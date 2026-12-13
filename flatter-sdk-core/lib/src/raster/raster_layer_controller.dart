import '../controller/native_overlay_controller.dart';
import '../controller/overlay_renderer_interface.dart';
import '../controller/overlay_hit_resolver.dart';
import '../controller/overlay_kind.dart';
import '../features/geo_point.dart';
import 'raster_layer.dart';
import 'raster_layer_entity.dart';
import 'raster_layer_manager.dart';
import 'raster_layer_overlay_renderer_interface.dart';
import '../controller/on_camera_change_receiver_interface.dart';
import '../map/map_camera_position_base.dart';
import 'dart:async';

class RasterLayerController<ActualLayer> extends NativeOverlayController<
    RasterLayerState,
    RasterLayerEntityInterface<ActualLayer>,
    ActualLayer> implements OnCameraChangeReceiverInterface {
  RasterLayerController(
      {required this.rasterLayerManager, required this.renderer});

  final RasterLayerManagerInterface<ActualLayer> rasterLayerManager;
  final RasterLayerOverlayRendererInterface<ActualLayer> renderer;

  @override
  RasterLayerOverlayRendererInterface<ActualLayer> get nativeRenderer =>
      renderer;

  final _upsertedIds = <String>{};

  @override
  bool preserveOnComposition(RasterLayerEntityInterface<ActualLayer> entity) =>
      _upsertedIds.contains(entity.state.id);

  Future<void> upsert(RasterLayerState state) => withRendererLock(() async {
        _upsertedIds.add(state.id);
        await putNative(state);
      });

  Future<void> removeById(String id) => withRendererLock(() async {
        await removeNative(id);
        _upsertedIds.remove(id);
      });

  Future<void> reapplyStyle() => withRendererLock(() async {
        final entities = allEntities().toList();
        if (entities.isEmpty) return;
        await renderer.onAdd([
          for (final entity in entities) OverlayAddParams(state: entity.state)
        ]);
        await renderer.onPostProcess();
      });

  @override
  final zIndex = 0;
  @override
  final kind = OverlayKind.RasterLayer;

  @override
  FutureOr<void> onCameraChanged(MapCameraPosition mapCameraPosition) =>
      renderer.onCameraChanged(mapCameraPosition);

  @override
  RasterLayerEntityInterface<ActualLayer>? find(GeoPointInterface position) =>
      rasterLayerManager.find(position);

  @override
  OverlayHit? resolveTap(GeoPointInterface position) => null;

  @override
  Iterable<RasterLayerEntityInterface<ActualLayer>> allEntities() =>
      rasterLayerManager.allEntities();
  @override
  RasterLayerEntityInterface<ActualLayer>? getEntity(String id) =>
      rasterLayerManager.getEntity(id);
  @override
  void registerEntity(RasterLayerEntityInterface<ActualLayer> entity) =>
      rasterLayerManager.registerEntity(entity);
  @override
  void removeEntity(String id) => rasterLayerManager.removeEntity(id);
  @override
  void clearEntities() {
    _upsertedIds.clear();
    rasterLayerManager.clear();
  }

  @override
  RasterLayerState stateOf(RasterLayerEntityInterface<ActualLayer> entity) =>
      entity.state;
  @override
  Object fingerprintOfState(RasterLayerState state) => state.fingerPrint();
  @override
  Object fingerprintOfEntity(RasterLayerEntityInterface<ActualLayer> entity) =>
      entity.fingerPrint;
  @override
  ActualLayer actualOf(RasterLayerEntityInterface<ActualLayer> entity) =>
      entity.layer;
  @override
  RasterLayerEntityInterface<ActualLayer> createEntity(
          RasterLayerState state, ActualLayer actual) =>
      RasterLayerEntity(state: state.copy(), layer: actual);
}
