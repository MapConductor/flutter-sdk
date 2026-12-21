import 'marker_icon_revision.dart';
import 'dart:async';

import '../controller/native_overlay_controller.dart';
import '../controller/overlay_hit_resolver.dart';
import '../controller/overlay_kind.dart';
import '../controller/overlay_renderer_interface.dart';
import '../features/geo_point.dart';
import 'marker.dart';
import 'abstract_marker_overlay_renderer.dart';
import 'marker_draw_order.dart';
import 'marker_draw_order_receiver.dart';
import 'marker_event_host_interface.dart';
import 'marker_entity.dart';
import 'marker_hit_pick.dart';
import 'marker_icon.dart';
import 'marker_ingestion_engine.dart';
import 'marker_manager.dart';
import 'marker_overlay_renderer_interface.dart';
import 'marker_tile_set.dart';

/// Native marker controller. The provider supplies the icon renderer and map holder.
abstract class AbstractMarkerController<ActualMarker>
    extends NativeOverlayController<MarkerState,
        MarkerEntityInterface<ActualMarker>, ActualMarker>
    with MarkerEventHostInterface<ActualMarker>
    implements MarkerDrawOrderReceiver {
  AbstractMarkerController({
    required this.markerManager,
    required this.renderer,
    required this.defaultIcon,
    OnMarkerEventHandler? clickListener,
    this.markerTileSet,
  }) {
    this.clickListener = clickListener;
    renderer.animateStartListener = dispatchAnimateStart;
    renderer.animateEndListener = dispatchAnimateEnd;
    final overlay = renderer;
    if (overlay is AbstractMarkerOverlayRenderer<ActualMarker>) {
      overlay.currentEntity = markerManager.getEntity;
    }
  }

  final MarkerManager<ActualMarker> markerManager;
  final MarkerOverlayRendererInterface<ActualMarker> renderer;
  final MarkerIconInterface defaultIcon;
  final MarkerTileSet? markerTileSet;

  final _tiledMarkerIds = <String>{};
  late final _defaultBitmap = defaultIcon.toBitmapIcon();
  bool _destroyed = false;

  @override
  bool isNativeEntity(MarkerEntityInterface<ActualMarker> entity) =>
      !entity.tiling;

  @override
  Future<void>? prepareOverlays(Iterable<MarkerState> states) {
    Set<Future<MarkerIconInterface>>? pending;
    for (final state in states) {
      final icon = state.icon ?? defaultIcon;
      if (icon is RasterizedMarkerIcon) (pending ??= {}).add(icon.ready);
    }
    return pending == null ? null : Future.wait(pending).then<void>((_) {});
  }

  @override
  Future<void> add(List<MarkerState> data) {
    final tileSet = markerTileSet;
    if (tileSet == null) return super.add(data);
    final snapshot = List<MarkerState>.of(data);
    return withRendererLock(() async {
      final preparation = prepareOverlays(snapshot);
      if (preparation != null) await preparation;
      if (_destroyed) return;
      final eligible = tileSet.eligibleIds(snapshot);
      await _ingest(snapshot, eligible.contains);
      if (_destroyed) return;
      _draggingMarkerIds.removeWhere((id) => !markerManager.hasEntity(id));
      await tileSet.syncTiles(_tiledMarkerIds
          .map(markerManager.getEntity)
          .whereType<MarkerEntityInterface<ActualMarker>>()
          .map((entity) => entity.state));
    });
  }

  @override
  Future<void> update(MarkerState state) {
    final tileSet = markerTileSet;
    if (tileSet == null) return super.update(state);
    return withRendererLock(() async {
      final preparation = prepareOverlays([state]);
      if (preparation != null) await preparation;
      if (_destroyed) return;
      final previous = markerManager.getEntity(state.id);
      if (previous == null) return;
      final wasTiled = _tiledMarkerIds.contains(state.id);
      await _ingest([state], (_) => wasTiled && MarkerTileSet.canTile(state),
          removeMissing: false);
      if (_destroyed || !tileSet.isTiled(state.id)) return;
      if (_tiledMarkerIds.contains(state.id)) {
        tileSet.update(markerManager.getEntity(state.id)!.state);
      } else {
        tileSet.remove(state.id);
      }
    });
  }

  Future<MarkerIngestionEngineResult> _ingest(
          List<MarkerState> data, bool Function(String) shouldTile,
          {bool removeMissing = true}) =>
      MarkerIngestionEngine.ingestWithOptions(
          data: data,
          markerManager: markerManager,
          renderer: renderer,
          defaultMarkerIcon: _defaultBitmap,
          tilingEnabled: true,
          tiledMarkerIds: _tiledMarkerIds,
          shouldTile: (state) => shouldTile(state.id),
          removeMissing: removeMissing,
          isCancelled: () => _destroyed);

  @override
  Future<void> clear() {
    final tileSet = markerTileSet;
    if (tileSet == null) return super.clear();
    return withRendererLock(() async {
      await _ingest(const [], (_) => false);
      if (_destroyed) return;
      _draggingMarkerIds.clear();
      await tileSet.clear();
    });
  }

  final _draggingMarkerIds = <String>{};
  late final nativeRenderer =
      _MarkerRendererAdapter<ActualMarker>(renderer, defaultIcon);

  @override
  final zIndex = 10;
  @override
  final kind = OverlayKind.Marker;

  @override
  Future<void> onDrawOrderFrameChanged(MarkerDrawOrderFrame frame) =>
      withRendererLock(() => renderer.onDrawOrderFrameChanged(
          frame, allEntities().where(isNativeEntity).toList()));

  void setDraggingState(MarkerState state, bool dragging) {
    if (dragging) {
      _draggingMarkerIds.add(state.id);
    } else {
      _draggingMarkerIds.remove(state.id);
    }
  }

  bool isDragging(MarkerState state) => _draggingMarkerIds.contains(state.id);

  @override
  void dispatchDragStart(MarkerState state) {
    setDraggingState(state, true);
    super.dispatchDragStart(state);
  }

  @override
  void dispatchDragEnd(MarkerState state) {
    setDraggingState(state, false);
    super.dispatchDragEnd(state);
  }

  @override
  void setClickListenerAny(Object? listener) =>
      clickListener = listener is OnMarkerEventHandler ? listener : null;

  @override
  MarkerEntityInterface<ActualMarker>? find(GeoPointInterface position) =>
      _pick(position, clickableOnly: false);

  MarkerEntityInterface<ActualMarker>? findClickable(
          GeoPointInterface position) =>
      _pick(position, clickableOnly: true);

  MarkerEntityInterface<ActualMarker>? _pick(GeoPointInterface position,
      {required bool clickableOnly}) {
    final project = renderer.holder.toScreenOffset;
    final touch = project(position);
    if (touch == null) return null;
    final candidates = allEntities()
        .where((entity) =>
            entity.visible &&
            entity.isRendered &&
            (!clickableOnly || entity.state.clickable))
        .toList();
    return MarkerHitPick.pick(touch, candidates, project,
        defaultIcon: defaultIcon);
  }

  @override
  OverlayHit? resolveTap(GeoPointInterface position) => null;

  @override
  Iterable<MarkerEntityInterface<ActualMarker>> allEntities() =>
      markerManager.allEntities();
  @override
  MarkerEntityInterface<ActualMarker>? getEntity(String id) =>
      markerManager.getEntity(id);
  @override
  void registerEntity(MarkerEntityInterface<ActualMarker> entity) =>
      markerManager.registerEntity(entity);
  @override
  void removeEntity(String id) {
    _draggingMarkerIds.remove(id);
    markerManager.removeEntity(id);
  }

  @override
  void clearEntities() {
    _draggingMarkerIds.clear();
    markerManager.clear();
  }

  @override
  MarkerState stateOf(MarkerEntityInterface<ActualMarker> entity) =>
      entity.state;
  @override
  Object fingerprintOfState(MarkerState state) =>
      (state.fingerPrint(), state.iconRevision);
  @override
  Object fingerprintOfEntity(MarkerEntityInterface<ActualMarker> entity) => (
        entity.fingerPrint,
        entity is MarkerEntity<ActualMarker> ? entity.iconRevision : 0
      );
  @override
  ActualMarker actualOf(MarkerEntityInterface<ActualMarker> entity) =>
      entity.marker as ActualMarker;
  @override
  MarkerEntityInterface<ActualMarker> createEntity(
          MarkerState state, ActualMarker actual) =>
      // A marker hidden for an animation stays hidden in its new entity.
      MarkerEntity(
          state: state,
          marker: actual,
          visible: markerManager.getEntity(state.id)?.visible ?? true,
          isRendered: true);

  @override
  Future<void> onEntityAdded(MarkerEntityInterface<ActualMarker> entity) async {
    if (entity.state.getAnimation() != null) await renderer.onAnimate(entity);
  }

  @override
  Future<void> onEntityUpdated(MarkerEntityInterface<ActualMarker> previous,
      MarkerEntityInterface<ActualMarker> current) async {
    if (previous.fingerPrint.animation != current.fingerPrint.animation &&
        current.state.getAnimation() != null) {
      await renderer.onAnimate(current);
    }
  }

  @override
  void destroy() {
    _destroyed = true;
    _tiledMarkerIds.clear();
    markerTileSet?.dispose();
    renderer.animateStartListener = null;
    renderer.animateEndListener = null;
    markerManager.destroy();
    super.destroy();
  }
}

class _MarkerRendererAdapter<ActualMarker> extends OverlayRendererInterface<
    ActualMarker, MarkerState, MarkerEntityInterface<ActualMarker>> {
  _MarkerRendererAdapter(this.renderer, this.defaultIcon);
  final MarkerOverlayRendererInterface<ActualMarker> renderer;
  final MarkerIconInterface defaultIcon;
  late final _defaultBitmap = defaultIcon.toBitmapIcon();

  BitmapIcon _bitmapOf(MarkerState state) =>
      state.icon?.toBitmapIcon() ?? _defaultBitmap;

  @override
  FutureOr<List<ActualMarker?>> onAdd(
          List<OverlayAddParams<MarkerState>> data) =>
      renderer.onAdd([
        for (final item in data)
          MarkerOverlayRendererInterfaceAddParamsInterface(state: item.state, bitmapIcon: _bitmapOf(item.state)),
      ]);

  @override
  FutureOr<List<ActualMarker?>> onChange(
          List<OverlayRendererInterfaceChangeParamsInterface<MarkerEntityInterface<ActualMarker>>>
              data) =>
      renderer.onChange([
        for (final item in data)
          MarkerOverlayRendererInterfaceChangeParamsInterface(
            current: item.current,
            prev: item.prev,
            bitmapIcon: _bitmapOf(item.current.state),
          ),
      ]);

  @override
  FutureOr<void> onRemove(List<MarkerEntityInterface<ActualMarker>> data) =>
      renderer.onRemove(data);
  @override
  FutureOr<void> onPostProcess() => renderer.onPostProcess();
}
