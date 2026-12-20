import 'dart:async';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter/foundation.dart' show listEquals;

import 'cluster_debug_hull_polygons.dart';
import 'marker_cluster_group.dart';
import 'marker_cluster_group_state.dart';
import 'marker_cluster_strategy.dart';
import 'spiderfy_leg_polylines.dart';

/// クラスタリングストラテジを地図へつなぐ配線。android-sdk の
/// `MarkerRenderingGroup` composable の Flutter 版で、その composable の
/// remember / LaunchedEffect / DisposableEffect をこの [MapContentEffect] の
/// 寿命が受け持つ。
///
/// プロバイダごとの違いは [MarkerRenderingSupport] に閉じているので、ここは
/// どのプロバイダ上でも同じコードで動く。サービスレジストリから
/// [MarkerRenderingSupportKey] を解決できないプロバイダでは何も描かない。
class MarkerRenderingGroup extends MapContentEffect {
  MarkerRenderingGroup(this._context)
    : _renderingSupport = _context.serviceRegistry.get(
        MarkerRenderingSupportKey,
      );

  final MapContentContext _context;
  final MarkerRenderingSupport<Object?>? _renderingSupport;
  final _markerCollector = MarkerCollector();

  /// The group's markers by id: an id keeps the object that first brought it
  /// and a later one gives it its values, as for the map's own markers
  /// (MapConductor/parity PLAN.md decision 3).
  final _owned = OwnedOverlays<MarkerState>(syncMarkerState);

  /// Values were copied into markers the strategy already has: the next
  /// delivery must reach it even though the objects are the same.
  bool _copied = false;
  StreamSubscription<Map<String, MarkerState>>? _collecting;
  StreamSubscription<bool>? _mapLoadedSubscription;
  bool _mapLoaded = true;
  bool _requestedInitialCameraUpdate = false;
  bool _disposed = false;

  MarkerClusterGroupState? _state;
  List<Object?>? _strategyKey;
  _Pipeline? _pipeline;
  bool _trackMarkerUpdates = true;

  /// The strategy currently drawing, for tests and diagnostics.
  MarkerClusterStrategy<Object?>? get strategy => _pipeline?.strategy;

  /// The controller currently registered with the map.
  StrategyMarkerController<Object?>? get markerController =>
      _pipeline?.markerController;

  @override
  void update(MarkerClusterGroupContribution contribution) => updateGroup(
    state:
        contribution.state ??
        (_ownedState = contribution.parameterState(_ownedState)),
    markers: contribution.markers,
    trackMarkerUpdates: contribution.trackMarkerUpdates,
  );

  /// The state Kotlin's parameter overload remembers when no state is given.
  MarkerClusterGroupState? _ownedState;

  /// Applies the latest declaration: the group's state and its markers.
  void updateGroup({
    required MarkerClusterGroupState state,
    required List<MarkerState> markers,
    required bool trackMarkerUpdates,
  }) {
    if (_disposed) return;
    final support = _renderingSupport;
    if (support == null) return;
    if (!identical(state, _state)) {
      _state?.removeListener(_onStateChanged);
      _state = state;
      state.addListener(_onStateChanged);
    }
    _startCollecting(support);
    final key = _strategyKeyOf(state);
    if (_pipeline == null || !listEquals(key, _strategyKey)) {
      _strategyKey = key;
      _pipeline?.dispose();
      _pipeline = _Pipeline.create(support, state, _context);
      _bindUpdateHandler(trackMarkerUpdates);
      _replayMarkers();
      _requestInitialCameraUpdate(support);
    } else if (trackMarkerUpdates != _trackMarkerUpdates) {
      _bindUpdateHandler(trackMarkerUpdates);
    }
    _trackMarkerUpdates = trackMarkerUpdates;
    final pipeline = _pipeline!;
    pipeline.legs
      ..legColor = state.spiderfyLegColor
      ..legWidth = state.spiderfyLegWidth;
    pipeline.hulls.enabled = state.debugHullPolygons;
    final change = _owned.set(markers);
    if (change.copied.isNotEmpty) _copied = true;
    _markerCollector.replaceAll(change.states);
  }

  // Kotlin の `remember(state.clusterRadiusPx, …)` の鍵。
  List<Object?> _strategyKeyOf(MarkerClusterGroupState state) => [
    state.clusterRadiusPx,
    state.minClusterSize,
    state.expandMargin,
    state.clusterIconProvider,
    state.onClusterClick,
    state.prepareExpand,
    state.spiderfyMinZoom,
    state.spiderfyMarkerSizePx,
    state.spiderfyMarkerMarginPx,
    state.onSpiderfyChange,
    state.enableZoomAnimation,
    state.enablePanAnimation,
    state.zoomAnimationDurationMillis,
    state.cameraIdleDebounceMillis,
    state.tileSize,
  ];

  void _onStateChanged() {
    if (!_disposed) unawaited(_context.invalidate());
  }

  void _startCollecting(MarkerRenderingSupport<Object?> support) {
    if (_collecting != null) return;
    final loaded = support.mapLoadedState;
    if (loaded != null) {
      _mapLoaded = false;
      _mapLoadedSubscription = loaded.listen((value) {
        _mapLoaded = value;
        if (value) {
          _replayMarkers();
          _requestInitialCameraUpdate(support);
        }
      });
    }
    _collecting = _markerCollector.flow.stream.listen(_deliver);
  }

  /// `markerCollector.flow.collectLatest { markerController.add(...) }`.
  /// Kotlin's StateFlow drops a value equal to the last (`MarkerState` is
  /// compared by value); a rebuild that declares equal markers is dropped
  /// here likewise. Without it every rebuild would re-cluster, collapse an
  /// open spiderfy, and -- with debug hulls, which rebuild the content before
  /// each animation -- feed itself.
  void _deliver(Map<String, MarkerState> markerMap) {
    final pipeline = _pipeline;
    if (!_mapLoaded || pipeline == null || _disposed) return;
    final last = pipeline.lastAdded;
    final copied = _copied;
    _copied = false;
    if (!copied &&
        last != null &&
        last.length == markerMap.length &&
        markerMap.entries.every((entry) {
          final previous = last[entry.key];
          return identical(previous, entry.value) || previous == entry.value;
        })) {
      return;
    }
    pipeline.lastAdded = Map.of(markerMap);
    unawaited(pipeline.markerController.add(markerMap.values.toList()));
  }

  void _replayMarkers() => _deliver(_markerCollector.flow.value);

  void _bindUpdateHandler(bool trackMarkerUpdates) {
    final pipeline = _pipeline;
    if (trackMarkerUpdates && pipeline != null) {
      // 判定はストラテジの元データ集合で行い、`getEntity(id) != null` では
      // 行わない。クラスタに飲み込まれたメンバーは自分の entity を持たない
      // ので、entity で判定すると転送が必要なマーカーだけを落としてしまう。
      _markerCollector.setUpdateHandler((markerState) {
        if (pipeline.strategy.hasSourceMarker(markerState.id)) {
          return pipeline.markerController.update(markerState);
        }
      });
    } else {
      _markerCollector.setUpdateHandler(null);
    }
  }

  void _requestInitialCameraUpdate(MarkerRenderingSupport<Object?> support) {
    if (!_mapLoaded || _pipeline == null || _requestedInitialCameraUpdate) {
      return;
    }
    _requestedInitialCameraUpdate = true;
    support.onMarkerRenderingReady();
  }

  @override
  void emit(MapViewScope scope) {
    final pipeline = _pipeline;
    if (pipeline == null) return;
    pipeline.hulls.emit(scope);
    pipeline.legs.emit(scope);
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _state?.removeListener(_onStateChanged);
    _state = null;
    unawaited(_collecting?.cancel());
    unawaited(_mapLoadedSubscription?.cancel());
    final pipeline = _pipeline;
    _pipeline = null;
    pipeline?.dispose();
    await _markerCollector.dispose();
  }
}

/// One strategy with its renderer and controllers: what Kotlin remembers
/// under the strategy's keys. Built with the provider's marker type.
class _Pipeline {
  _Pipeline._({
    required this.strategy,
    required this.markerController,
    required this.legs,
    required this.hulls,
    required void Function() teardown,
  }) : _teardown = teardown;

  static _Pipeline create(
    MarkerRenderingSupport<Object?> renderingSupport,
    MarkerClusterGroupState state,
    MapContentContext context,
  ) => renderingSupport.withActualMarker(<A>(support) {
    final strategy = MarkerClusterStrategy<A>(
      clusterRadiusPx: state.clusterRadiusPx,
      minClusterSize: state.minClusterSize,
      expandMargin: state.expandMargin,
      clusterIconProvider: state.clusterIconProvider,
      onClusterClick: state.onClusterClick,
      prepareExpand: state.prepareExpand,
      spiderfyMinZoom: state.spiderfyMinZoom,
      spiderfyMarkerSizePx: state.spiderfyMarkerSizePx,
      spiderfyMarkerMarginPx: state.spiderfyMarkerMarginPx,
      onSpiderfyChange: state.onSpiderfyChange,
      enableZoomAnimation: state.enableZoomAnimation,
      enablePanAnimation: state.enablePanAnimation,
      zoomAnimationDurationMillis: state.zoomAnimationDurationMillis,
      debugHullPolygons: state.debugHullPolygons,
      cameraIdleDebounceMillis: state.cameraIdleDebounceMillis,
      tileSize: state.tileSize,
    );
    final renderer = support.createMarkerRenderer(strategy);
    final markerController = StrategyMarkerController<A>(
      strategy: strategy,
      renderer: renderer,
    );
    final eventController = support.createMarkerEventController(
      markerController,
      renderer,
    );
    context.controller.registerOverlayController(markerController);
    support.registerMarkerEventController(eventController);
    final legs = SpiderfyLegEffects(
      strategy: strategy,
      invalidate: context.invalidate,
    );
    final hulls = DebugHullPolygonEffects(
      strategy: strategy,
      invalidate: context.invalidate,
    );
    return _Pipeline._(
      strategy: strategy,
      markerController: markerController,
      legs: legs,
      hulls: hulls,
      teardown: () {
        strategy.dispose();
        context.controller.unregisterOverlayController(markerController);
        support.unregisterMarkerEventController(eventController);
      },
    );
  });

  final MarkerClusterStrategy<Object?> strategy;
  final StrategyMarkerController<Object?> markerController;
  final SpiderfyLegEffects legs;
  final DebugHullPolygonEffects hulls;
  final void Function() _teardown;
  Map<String, MarkerState>? lastAdded;

  void dispose() {
    legs.dispose();
    hulls.dispose();
    _teardown();
  }
}
