import 'dart:async';

import '../controller/on_camera_change_receiver_interface.dart';
import '../controller/overlay_controller_interface.dart';
import '../controller/overlay_hit_resolver.dart';
import '../controller/overlay_kind.dart';
import '../features/geo_point.dart';
import '../features/geo_rect_bounds.dart';
import '../map/map_camera_position_base.dart';
import '../mutex.dart';
import '../overlay_added_tracker.dart';
import 'abstract_marker_overlay_renderer.dart';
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
    final overlay = renderer;
    if (overlay is AbstractMarkerOverlayRenderer<ActualMarker>) {
      overlay.currentEntity = (id) => strategy.markerManager.getEntity(id);
    }
  }

  final MarkerRenderingStrategyInterface<ActualMarker> strategy;
  @override
  final MarkerOverlayRendererInterface<ActualMarker> renderer;
  final MarkerIconInterface? defaultIcon;
  final _mutex = Mutex();

  GeoRectBounds? _lastKnownBounds;
  Map<String, MarkerState>? _pendingStates;

  /// The ids of the last hand-over, all of which the strategy has (see
  /// [_took]).
  Set<String> _handed = const {};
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
  Future<void> add(List<MarkerState> data) async {
    final snapshot = List<MarkerState>.of(data);
    final added = await _mutex.withLock(() async {
      if (_destroyed) return const <MarkerState>[];
      final bounds = _lastKnownBounds;
      if (bounds == null) {
        _pendingStates = {for (final state in snapshot) state.id: state};
        return const <MarkerState>[];
      }
      _pendingStates = null;
      await strategy.onAdd(snapshot, bounds, renderer);
      return _took(snapshot);
    });
    _notifyAdded(added);
  }

  /// [data] was handed to the strategy: the states new since the last
  /// hand-over. A state is on the map once the strategy has it. A clustering
  /// strategy draws it as itself or inside a cluster, and the members of a
  /// cluster have no entity of their own, so the manager cannot tell. An id
  /// that leaves the list is forgotten, so adding it again reports it again.
  /// Same as android-sdk-core and js-sdk-core.
  List<MarkerState> _took(List<MarkerState> data) {
    final previous = _handed;
    _handed = {for (final state in data) state.id};
    return [
      for (final state in data)
        if (!previous.contains(state.id)) state,
    ];
  }

  /// Outside the lock, as the other controllers report theirs: `onAdded`,
  /// and the collections' add progress (a `markers(...)` inside a
  /// MarkerClusterGroup gets its onAddEnd from this).
  void _notifyAdded(List<MarkerState> states) {
    if (states.isEmpty) return;
    if (!OverlayAddedListeners.active &&
        !states.any((state) => state.onAdded != null)) {
      return;
    }
    notifyOverlaysAdded<MarkerState>(states, (state) => state.onAdded);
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
  Future<void> onCameraChanged(MapCameraPosition mapCameraPosition) async {
    final added = await _mutex.withLock(() async {
      if (_destroyed) return const <MarkerState>[];
      final bounds = mapCameraPosition.visibleRegion?.bounds;
      if (bounds != null && !bounds.isEmpty) _lastKnownBounds = bounds;
      await strategy.onCameraChanged(mapCameraPosition, renderer);
      final pending = _pendingStates;
      final viewport = _lastKnownBounds;
      if (_destroyed || pending == null || viewport == null) {
        return const <MarkerState>[];
      }
      final states = pending.values.toList();
      await strategy.onAdd(states, viewport, renderer);
      _pendingStates = null;
      return _took(states);
    });
    _notifyAdded(added);
  }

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
    _handed = const {};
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
