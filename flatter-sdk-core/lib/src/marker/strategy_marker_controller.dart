import 'dart:async';

import '../controller/on_camera_change_receiver_interface.dart';
import '../controller/overlay_controller_interface.dart';
import '../controller/overlay_hit_resolver.dart';
import '../controller/overlay_kind.dart';
import '../features/geo_point.dart';
import '../features/geo_rect_bounds.dart';
import '../map/map_camera_position_base.dart';
import '../mutex.dart';
import 'marker.dart';
import 'marker_draw_order.dart';
import 'marker_draw_order_receiver.dart';
import 'marker_entity.dart';
import 'marker_event_host_interface.dart';
import 'marker_hit_pick.dart';
import 'marker_icon.dart';
import 'marker_manager.dart';
import 'marker_overlay_renderer_interface.dart';
import 'marker_rendering_strategy_interface.dart';

class StrategyMarkerController<ActualMarker> extends SlottedOverlayController<
        MarkerState, MarkerEntityInterface<ActualMarker>>
    with MarkerEventHostInterface<ActualMarker>
    implements OnCameraChangeReceiverInterface, MarkerDrawOrderReceiver {
  StrategyMarkerController({
    required this.strategy,
    required this.renderer,
    this.defaultIcon,
  }) {
    renderer.animateStartListener = dispatchAnimateStart;
    renderer.animateEndListener = dispatchAnimateEnd;
  }

  final MarkerRenderingStrategyInterface<ActualMarker> strategy;
  @override
  final MarkerOverlayRendererInterface<ActualMarker> renderer;
  final MarkerIconInterface? defaultIcon;
  final _mutex = Mutex();

  GeoRectBounds? _lastKnownBounds;
  Map<String, MarkerState>? _pendingStates;
  bool _destroyed = false;
  @override
  MarkerManager<ActualMarker> get markerManager => strategy.markerManager;
  @override
  int get zIndex => 10;
  @override
  OverlayKind get kind => OverlayKind.Marker;
  @override
  OverlayHit? resolveTap(GeoPointInterface position) => null;

  @override
  Future<void> add(List<MarkerState> data) {
    final snapshot = List<MarkerState>.of(data);
    return _mutex.withLock(() async {
      if (_destroyed) return;
      final bounds = _lastKnownBounds;
      if (bounds == null) {
        _pendingStates = {for (final state in snapshot) state.id: state};
        return;
      }
      _pendingStates = null;
      await strategy.onAdd(snapshot, bounds, renderer);
    });
  }

  @override
  Future<void> update(MarkerState state) => _mutex.withLock(() async {
        if (_destroyed) return;
        final bounds = _lastKnownBounds;
        if (bounds == null) {
          if (_pendingStates?.containsKey(state.id) ?? false) {
            _pendingStates![state.id] = state;
          }
          return;
        }
        await strategy.onUpdate(state, bounds, renderer);
      });

  @override
  Future<void> onCameraChanged(MapCameraPosition mapCameraPosition) =>
      _mutex.withLock(() async {
        if (_destroyed) return;
        final bounds = mapCameraPosition.visibleRegion?.bounds;
        if (bounds != null && !bounds.isEmpty) _lastKnownBounds = bounds;
        await strategy.onCameraChanged(mapCameraPosition, renderer);
        final pending = _pendingStates;
        final viewport = _lastKnownBounds;
        if (_destroyed || pending == null || viewport == null) return;
        await strategy.onAdd(pending.values.toList(), viewport, renderer);
        _pendingStates = null;
      });

  @override
  Future<void> onDrawOrderFrameChanged(MarkerDrawOrderFrame frame) =>
      _mutex.withLock(() async {
        if (!_destroyed) {
          await renderer.onDrawOrderFrameChanged(
              frame, markerManager.allEntities());
        }
      });

  @override
  Future<void> clear() => _mutex.withLock(() async {
        if (!_destroyed) await _clear();
      });

  Future<void> _clear() async {
    final entities = markerManager.allEntities();
    if (entities.isNotEmpty) await renderer.onRemove(entities);
    strategy.clear();
    _pendingStates = null;
    await renderer.onPostProcess();
  }

  @override
  void destroy() {
    if (_destroyed) return;
    _destroyed = true;
    renderer.animateStartListener = null;
    renderer.animateEndListener = null;
    unawaited(_mutex.withLock(_clear));
  }

  @override
  MarkerEntityInterface<ActualMarker>? getEntity(String id) =>
      markerManager.getEntity(id);
  @override
  bool has(String id) => markerManager.hasEntity(id);
  @override
  void setClickListenerAny(Object? listener) =>
      clickListener = listener is OnMarkerEventHandler ? listener : null;

  @override
  MarkerEntityInterface<ActualMarker>? find(GeoPointInterface position) =>
      _pick(position, clickableOnly: false);
  @override
  MarkerEntityInterface<ActualMarker>? findClickable(
          GeoPointInterface position) =>
      _pick(position, clickableOnly: true);

  MarkerEntityInterface<ActualMarker>? _pick(GeoPointInterface position,
      {required bool clickableOnly}) {
    final project = renderer.holder.toScreenOffset;
    final touch = project(position);
    if (touch == null) return null;
    final bounds =
        MarkerHitPick.searchBounds(position, touch, project);
    final candidates = (bounds == null
            ? markerManager.allEntities()
            : markerManager.findMarkersInBounds(bounds))
        .where((entity) =>
            entity.visible &&
            entity.isRendered &&
            (!clickableOnly || entity.state.clickable))
        .toList();
    return MarkerHitPick.pick(touch, candidates, project,
        defaultIcon: defaultIcon);
  }
}
