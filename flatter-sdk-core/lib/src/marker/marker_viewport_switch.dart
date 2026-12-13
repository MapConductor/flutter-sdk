import 'dart:async';
import 'dart:math' as math;

import '../map/map_camera_position_base.dart';
import '../mutex.dart';
import '../spherical/expand_bounds.dart';
import 'marker.dart';
import 'marker_entity.dart';
import 'marker_manager.dart';
import 'marker_overlay_renderer_interface.dart';
import 'marker_viewport_policy.dart';

enum MarkerViewportSwitchMode { Tile, Native }

/// Switches the tile layer and its promoted markers as one serialized update.
/// Providers call [retract] before replacing the marker collection and
/// [requestReapply] after ingestion.
class MarkerViewportSwitch<ActualMarker> {
  MarkerViewportSwitch({
    required this.markerManager,
    required this.renderer,
    required this.defaultMarkerIcon,
    required this.semaphore,
    MarkerViewportPolicy? policy,
    required this.setTileLayerVisible,
    required this.invalidateTiles,
  }) : policy = policy ?? MarkerViewportPolicy.Default;

  final MarkerManager<ActualMarker> markerManager;
  final MarkerOverlayRendererInterface<ActualMarker> renderer;
  final BitmapIcon defaultMarkerIcon;
  final Mutex semaphore;
  final MarkerViewportPolicy policy;
  final FutureOr<void> Function(bool) setTileLayerVisible;
  final FutureOr<void> Function() invalidateTiles;

  MarkerViewportSwitchMode _mode = MarkerViewportSwitchMode.Tile;
  MarkerViewportSwitchMode get mode => _mode;
  final _nativeIds = <String>{};
  int get nativeCount => _nativeIds.length;
  bool isPromoted(String id) => _nativeIds.contains(id);
  Timer? _pending;
  MapCameraPosition? _lastCamera;
  int _generation = 0;
  bool _destroyed = false;
  var _lastNotification = (MarkerViewportSwitchMode.Tile, 0);

  static MarkerViewportSwitchMode decide({
    required MarkerViewportSwitchMode current,
    required MarkerViewportPolicy policy,
    required double zoom,
    required int nearCount,
  }) {
    if (!policy.enabled || zoom < policy.minZoom)
      return MarkerViewportSwitchMode.Tile;
    return switch (current) {
      MarkerViewportSwitchMode.Tile => nearCount <= policy.nativeMaxCount
          ? MarkerViewportSwitchMode.Native
          : MarkerViewportSwitchMode.Tile,
      MarkerViewportSwitchMode.Native => nearCount >= policy.tileMinCount
          ? MarkerViewportSwitchMode.Tile
          : MarkerViewportSwitchMode.Native,
    };
  }

  void onCameraChanged(MapCameraPosition camera) {
    if (_destroyed) return;
    _lastCamera = camera;
    if (!policy.enabled) return;
    _pending?.cancel();
    final generation = ++_generation;
    _pending = Timer(Duration(milliseconds: policy.settleDelayMillis), () {
      _pending = null;
      unawaited(semaphore.withLock(() async {
        if (_destroyed || generation != _generation) return;
        await _evaluate(camera);
      }));
    });
  }

  void requestReapply() {
    final camera = _lastCamera;
    if (camera != null) onCameraChanged(camera);
  }

  Future<void> release(String id) => semaphore.withLock(() async {
        if (_destroyed || !isPromoted(id)) return;
        await _demote([id]);
        await renderer.onPostProcess();
      });

  Future<void> retract() {
    _pending?.cancel();
    _pending = null;
    _generation++;
    return semaphore.withLock(_restoreTiles);
  }

  void destroy() {
    if (_destroyed) return;
    _destroyed = true;
    unawaited(retract());
  }

  Future<void> _evaluate(MapCameraPosition camera) async {
    final bounds = camera.visibleRegion?.bounds;
    if (bounds == null || bounds.isEmpty) return;
    final near = markerManager
        .findMarkersInBounds(expandBounds(bounds, policy.expandMargin))
        .where((entity) => entity.tiling || isPromoted(entity.state.id))
        .toList();
    final next = decide(
        current: mode,
        policy: policy,
        zoom: camera.zoom,
        nearCount: near.length);
    if (next == MarkerViewportSwitchMode.Tile) {
      await _restoreTiles();
      return;
    }
    if (mode != MarkerViewportSwitchMode.Native) {
      await setTileLayerVisible(false);
      _mode = MarkerViewportSwitchMode.Native;
    }
    final desiredIds = near.map((entity) => entity.state.id).toSet();
    final stale = _nativeIds.difference(desiredIds);
    await _demote(stale);
    final pending =
        near.where((entity) => !isPromoted(entity.state.id)).toList();
    if (pending.isEmpty && stale.isEmpty) {
      _notify();
      return;
    }
    const batchSize = 250;
    for (var start = 0; start < pending.length; start += batchSize) {
      final batch =
          pending.sublist(start, math.min(start + batchSize, pending.length));
      final added = await renderer.onAdd([
        for (final entity in batch)
          MarkerOverlayRendererInterfaceAddParamsInterface(
              state: entity.state,
              bitmapIcon:
                  entity.state.icon?.toBitmapIcon() ?? defaultMarkerIcon),
      ]);
      if (added.length == batch.length) {
        for (var i = 0; i < batch.length; i++) {
          final handle = added[i];
          final entity = batch[i];
          if (handle == null) continue;
          markerManager.registerEntity(MarkerEntity(
              marker: handle,
              state: entity.state,
              visible: entity.visible,
              isRendered: true));
          _nativeIds.add(entity.state.id);
        }
      } else {
        throw StateError(
            'Renderer returned ${added.length} handles for ${batch.length} requests');
      }
      if (start + batchSize < pending.length) {
        await Future<void>.delayed(Duration.zero);
      }
    }
    await renderer.onPostProcess();
    _notify();
  }

  Future<void> _restoreTiles() async {
    if (_mode == MarkerViewportSwitchMode.Tile && _nativeIds.isEmpty) return;
    if (_nativeIds.isNotEmpty) {
      await _demote(_nativeIds.toList());
      await renderer.onPostProcess();
    }
    await invalidateTiles();
    await setTileLayerVisible(true);
    _mode = MarkerViewportSwitchMode.Tile;
    _notify();
  }

  Future<void> _demote(Iterable<String> ids) async {
    final entities = ids
        .map(markerManager.getEntity)
        .whereType<MarkerEntityInterface<ActualMarker>>()
        .where((entity) => entity.marker != null)
        .toList();
    if (entities.isNotEmpty) {
      await renderer.onRemove(entities);
      for (final entity in entities) {
        markerManager.registerEntity(MarkerEntity(
            marker: null,
            state: entity.state,
            visible: entity.visible,
            isRendered: true,
            tiling: true));
      }
    }
    _nativeIds.removeAll(ids);
  }

  void _notify() {
    final current = (mode, nativeCount);
    if (current == _lastNotification) return;
    _lastNotification = current;
    policy.onModeChanged?.call(mode == MarkerViewportSwitchMode.Native, nativeCount);
  }
}
