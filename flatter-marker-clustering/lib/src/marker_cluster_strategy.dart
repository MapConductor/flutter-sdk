import 'dart:async';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import 'cluster_components.dart';
import 'cluster_planner.dart';
import 'cluster_render_state.dart';
import 'marker_cluster.dart';

/// 近くのマーカーを 1 つにまとめて描くマーカーレンダリングストラテジ。
///
/// このクラスが持つのは**元データの保持と段取り**だけで、実際の仕事は
/// [ClusterComponents] が組み立てた責務ごとの部品へ渡す（スケジューラ・
/// 計画・併合・幾何・描画・アニメーション・spiderfy）。
///
/// android-sdk の `MarkerClusterStrategy` と同じ引数・既定値。Kotlin は
/// `AbstractMarkerRenderingStrategy<Any>` だが、Dart の型引数は実行時に
/// 検査されるので、プロバイダのマーカー型 [ActualMarker] を持つ
/// （[MarkerClusterGroup] は `MarkerRenderingSupport.withActualMarker` で
/// 型を合わせて作る）。
///
/// [clusterRadiusPx] はタイル座標（256 = 1 タイル）の px、
/// [spiderfyMarkerSizePx] / [spiderfyMarkerMarginPx] は holder の画面座標の
/// 単位。どちらも Flutter では論理 px で、端末の密度を掛けない。
class MarkerClusterStrategy<ActualMarker>
    extends AbstractMarkerRenderingStrategy<ActualMarker> {
  MarkerClusterStrategy({
    double clusterRadiusPx = DEFAULT_CLUSTER_RADIUS_PX,
    int minClusterSize = DEFAULT_MIN_CLUSTER_SIZE,
    double expandMargin = DEFAULT_EXPAND_MARGIN,
    MarkerIconInterface Function(int)? clusterIconProvider,
    MarkerIconInterface Function(int, int)? clusterIconProviderWithTurn,
    void Function(MarkerCluster)? onClusterClick,
    Future<void> Function(List<MarkerState>)? prepareExpand,
    double? spiderfyMinZoom,
    double spiderfyMarkerSizePx = DEFAULT_SPIDERFY_MARKER_SIZE_PX,
    double spiderfyMarkerMarginPx = DEFAULT_SPIDERFY_MARKER_MARGIN_PX,
    void Function(bool)? onSpiderfyChange,
    bool enableZoomAnimation = false,
    bool enablePanAnimation = false,
    int zoomAnimationDurationMillis = DEFAULT_ZOOM_ANIMATION_DURATION_MILLIS,
    bool debugHullPolygons = false,
    int cameraIdleDebounceMillis = DEFAULT_CAMERA_DEBOUNCE_MILLIS,
    double tileSize = DEFAULT_TILE_SIZE,
    HexGeocellInterface? geocell,
    MarkerIconInterface? defaultIcon,
  }) : this._(
         defaultIcon ?? DefaultMarkerIcon(),
         geocell ?? HexGeocell.defaultGeocell(),
         clusterRadiusPx: clusterRadiusPx,
         minClusterSize: minClusterSize,
         expandMargin: expandMargin,
         clusterIconProvider: clusterIconProvider ?? DEFAULT_ICON_PROVIDER,
         clusterIconProviderWithTurn: clusterIconProviderWithTurn,
         onClusterClick: onClusterClick,
         prepareExpand: prepareExpand,
         spiderfyMinZoom: spiderfyMinZoom,
         spiderfyMarkerSizePx: spiderfyMarkerSizePx,
         spiderfyMarkerMarginPx: spiderfyMarkerMarginPx,
         onSpiderfyChange: onSpiderfyChange,
         enableZoomAnimation: enableZoomAnimation,
         enablePanAnimation: enablePanAnimation,
         zoomAnimationDurationMillis: zoomAnimationDurationMillis,
         cameraIdleDebounceMillis: cameraIdleDebounceMillis,
         tileSize: tileSize,
       );

  MarkerClusterStrategy._(
    MarkerIconInterface defaultIcon,
    HexGeocellInterface geocell, {
    required double clusterRadiusPx,
    required int minClusterSize,
    required double expandMargin,
    required MarkerIconInterface Function(int) clusterIconProvider,
    required MarkerIconInterface Function(int, int)?
    clusterIconProviderWithTurn,
    required void Function(MarkerCluster)? onClusterClick,
    required Future<void> Function(List<MarkerState>)? prepareExpand,
    required double? spiderfyMinZoom,
    required double spiderfyMarkerSizePx,
    required double spiderfyMarkerMarginPx,
    required void Function(bool)? onSpiderfyChange,
    required bool enableZoomAnimation,
    required bool enablePanAnimation,
    required int zoomAnimationDurationMillis,
    required int cameraIdleDebounceMillis,
    required double tileSize,
  }) : _defaultIcon = defaultIcon,
       _geocell = geocell,
       _clusterRadiusPx = clusterRadiusPx,
       _minClusterSize = minClusterSize,
       _expandMargin = expandMargin,
       _clusterIconProvider = clusterIconProvider,
       _clusterIconProviderWithTurn = clusterIconProviderWithTurn,
       _onClusterClick = onClusterClick,
       _prepareExpandCallback = prepareExpand,
       _spiderfyMinZoom = spiderfyMinZoom,
       _spiderfyMarkerSizePx = spiderfyMarkerSizePx,
       _spiderfyMarkerMarginPx = spiderfyMarkerMarginPx,
       _onSpiderfyChange = onSpiderfyChange,
       _enableZoomAnimation = enableZoomAnimation,
       _enablePanAnimation = enablePanAnimation,
       _zoomAnimationDurationMillis = zoomAnimationDurationMillis,
       _cameraIdleDebounceMillis = cameraIdleDebounceMillis,
       _tileSize = tileSize,
       markerManager = MarkerManager<ActualMarker>(
         geocell: geocell,
         minMarkerCount: 0,
       ),
       super(defaultIcon: defaultIcon);

  final MarkerIconInterface _defaultIcon;
  final HexGeocellInterface _geocell;
  final double _clusterRadiusPx;
  final int _minClusterSize;
  final double _expandMargin;
  final MarkerIconInterface Function(int) _clusterIconProvider;
  final MarkerIconInterface Function(int, int)? _clusterIconProviderWithTurn;
  final void Function(MarkerCluster)? _onClusterClick;
  final Future<void> Function(List<MarkerState>)? _prepareExpandCallback;
  final double? _spiderfyMinZoom;
  final double _spiderfyMarkerSizePx;
  final double _spiderfyMarkerMarginPx;
  final void Function(bool)? _onSpiderfyChange;
  final bool _enableZoomAnimation;
  final bool _enablePanAnimation;
  final int _zoomAnimationDurationMillis;
  final int _cameraIdleDebounceMillis;
  final double _tileSize;

  @override
  final MarkerManager<ActualMarker> markerManager;

  final _sourceStates = <String, MarkerState>{};

  // マーカー全体の指紋。MarkerState の == は値比較なので、その場で書き換えた
  // 状態を自分自身と比べると必ず「変化なし」になり、`markerState.position = …`
  // では再クラスタが起きない。指紋の比較ならそれを捕まえられる。
  final _sourceFingerprints = <String, MarkerFingerPrint>{};
  int _sourceStateVersion = 0;

  final _renderedMarkerEntities =
      <String, MarkerEntityInterface<ActualMarker>>{};

  final _debugInfoFlow = StateFlowDelegate<List<MarkerClusterDebugInfo>>(
    const [],
  );
  StateFlowDelegate<List<MarkerClusterDebugInfo>> get debugInfoFlow =>
      _debugInfoFlow;

  bool _forceNextRender = false;
  final _renderState = ClusterRenderState();

  /// 内部部品の差し替え口。**生成直後・利用開始前にだけ**設定してよい
  /// （[components] は最初に触れた時点で確定する）。検証用。
  ClusterComponentsOverrides<ActualMarker>? componentOverrides;

  // 部品はストラテジ自身のメソッド（onRender）と状態（sourceStates）を参照する
  // ため、全フィールドが揃ってから作る必要がある。late にしているのはそのため。
  late final ClusterComponents<ActualMarker> components =
      ClusterComponents<ActualMarker>(
        geocell: _geocell,
        clusterRadiusPx: _clusterRadiusPx,
        minClusterSize: _minClusterSize,
        tileSize: _tileSize,
        cameraIdleDebounceMillis: _cameraIdleDebounceMillis,
        zoomAnimationDurationMillis: _zoomAnimationDurationMillis,
        spiderfyMinZoom: _spiderfyMinZoom,
        spiderfyMarkerSizePx: _spiderfyMarkerSizePx,
        spiderfyMarkerMarginPx: _spiderfyMarkerMarginPx,
        prepareExpand: _prepareExpandCallback,
        onSpiderfyChange: _onSpiderfyChange,
        markerManager: markerManager,
        renderedMarkerEntities: _renderedMarkerEntities,
        defaultMarkerIcon: _defaultIcon,
        onRender: _renderClusters,
        sourceStateProvider: (id) => _sourceStates[id],
        overrides: componentOverrides,
      );

  /// クラスタ計算のあと、マーカーのアニメーションが始まる前に呼ばれ、返るまで
  /// 待たれる。[MarkerClusterGroup] が凸包ポリゴンの更新を確定させるために使う。
  Future<void> Function(List<MarkerClusterDebugInfo>)? onBeforeAnimation;

  /// 開いている spiderfy の脚。閉じているときは空。
  StateFlowDelegate<List<SpiderfyLeg>> get spiderfyLegsFlow =>
      components.spiderfy.legsFlow;

  @override
  void clear() {
    _sourceStates.clear();
    _sourceFingerprints.clear();
    _sourceStateVersion = 0;
    markerManager.clear();
    _debugInfoFlow.value = const [];
    _renderedMarkerEntities.clear();
    _renderState.reset();
    components.scheduler.reset();
    components.spiderfy.reset();
    _forceNextRender = false;
  }

  /// Stops pending timers. A Dart addition for a group leaving the map.
  void dispose() {
    components.scheduler.dispose();
    onBeforeAnimation = null;
  }

  /// このマーカーを既にストラテジへ渡してあるか。
  /// [MarkerClusterGroup] は更新ハンドラの呼び出しをこれで絞る。
  bool hasSourceMarker(String id) => _sourceStates.containsKey(id);

  /// 次の描画でクラスタを必ず計算し直す（カバー範囲による早期終了を飛ばす）。
  void forceRender() {
    _forceNextRender = true;
    final scheduler = components.scheduler;
    final cameraPosition = scheduler.lastCameraPosition;
    if (cameraPosition == null) return;
    final viewport = scheduler.lastKnownViewport ?? scheduler.lastUsedViewport;
    if (viewport == null) return;
    final renderer = scheduler.lastRenderer;
    if (renderer == null) return;
    scheduler.enqueue(
      cameraPosition,
      viewport,
      renderer,
      scheduler.nextToken(),
    );
  }

  @override
  Future<bool> onAdd(
    List<MarkerState> data,
    GeoRectBounds viewport,
    MarkerOverlayRendererInterface<ActualMarker> renderer,
  ) async {
    // 描画ワーカーが sourceStates を走査するので、書き換えも同じ semaphore で守る。
    await semaphore.withLock(() => _updateSourceStates(data));
    final scheduler = components.scheduler;
    final cameraPosition = scheduler.lastCameraPosition;
    if (cameraPosition == null) return true;
    scheduler.enqueue(
      cameraPosition,
      viewport,
      renderer,
      scheduler.currentToken,
    );
    return true;
  }

  @override
  Future<bool> onUpdate(
    MarkerState state,
    GeoRectBounds viewport,
    MarkerOverlayRendererInterface<ActualMarker> renderer,
  ) async {
    await semaphore.withLock(() {
      final nextFingerPrint = state.fingerPrint();
      final prevFingerPrint = _sourceFingerprints[state.id];
      _sourceStates[state.id] = state;
      _sourceFingerprints[state.id] = nextFingerPrint;
      if (prevFingerPrint != nextFingerPrint) {
        _sourceStateVersion++;
      }
    });
    final scheduler = components.scheduler;
    final cameraPosition = scheduler.lastCameraPosition;
    if (cameraPosition == null) return true;
    scheduler.enqueue(
      cameraPosition,
      viewport,
      renderer,
      scheduler.currentToken,
    );
    return true;
  }

  @override
  Future<void> onCameraChanged(
    MapCameraPosition cameraPosition,
    MarkerOverlayRendererInterface<ActualMarker> renderer,
  ) async {
    components.scheduler.onCameraChanged(cameraPosition, renderer);
  }

  void _updateSourceStates(List<MarkerState> data) {
    final nextIds = {for (final state in data) state.id};
    final removedIds = _sourceStates.keys
        .where((id) => !nextIds.contains(id))
        .toList();
    var changed = false;
    for (final id in removedIds) {
      _sourceStates.remove(id);
      _sourceFingerprints.remove(id);
      changed = true;
    }
    for (final state in data) {
      final nextFingerPrint = state.fingerPrint();
      if (_sourceFingerprints[state.id] != nextFingerPrint) {
        changed = true;
      }
      _sourceStates[state.id] = state;
      _sourceFingerprints[state.id] = nextFingerPrint;
    }
    if (changed) {
      _sourceStateVersion++;
    }
  }

  Future<void> _renderClusters(
    MapCameraPosition cameraPosition,
    GeoRectBounds viewport,
    MarkerOverlayRendererInterface<ActualMarker> renderer,
    int token,
  ) => semaphore.withLock(() async {
    final scheduler = components.scheduler;
    if (!scheduler.isCurrent(token)) return;

    final zoom = cameraPosition.zoom;
    final expandedBounds = expandBounds(viewport, _expandMargin);
    final zoomChange = _renderState.updateClusteringTurn(zoom);
    final sourceStateVersionSnapshot = _sourceStateVersion;
    final stableSource =
        sourceStateVersionSnapshot == _renderState.sourceStateVersion;
    final previousCamera = _renderState.renderCameraPosition;
    final cameraMoved =
        previousCamera != null &&
        components.geometry.hasCameraMoved(previousCamera, cameraPosition);
    final animateTransitions =
        (_enableZoomAnimation && zoomChange.zoomChanged) ||
        (_enablePanAnimation && cameraMoved);
    final forced = _forceNextRender;
    _forceNextRender = false;
    scheduler.lastUsedViewport = viewport;

    // 再クラスタ（カメラ移動・データ変更）は開いている扇を必ず閉じ、
    // 開きかけの処理も無効にする。
    await components.spiderfy.invalidateAndCollapse(renderer);

    final coverage = _renderState.coverageBounds;
    final covered =
        _renderState.isCommittedAt(zoom) &&
        coverage != null &&
        components.geometry.containsBounds(coverage, expandedBounds);
    if (!forced && !zoomChange.zoomChanged && covered && stableSource) {
      _renderState.renderCameraPosition = cameraPosition;
      return;
    }

    await components.markerRenderer.cleanupStaleMarkers(
      currentZoom: zoom,
      renderer: renderer,
      skipClusterRemoval: animateTransitions,
      isKnownSourceMarker: _sourceStates.containsKey,
    );

    // クラスタ ID にはズームが埋まっているので、ズームが変われば前回の
    // 割り当ては使えない。計画が途中で打ち切られてもここで捨ててある。
    if (zoomChange.zoomChanged) {
      _renderState.assignments = const {};
    }

    final plan = await components.planner.plan(
      sourceStates: _sourceStates.values,
      expandedBounds: expandedBounds,
      zoom: zoom,
      effectiveRadiusPx: components.builder.effectiveClusterRadiusPx(zoom),
      zoomChanged: zoomChange.zoomChanged,
      tileSize: _tileSize,
      cache: _renderState.toPlanCache(),
    );

    final debugInfos = [
      for (final entry in plan.entries)
        if (entry is PlannedEntryCluster) _toDebugInfo(entry.cluster),
    ];
    final desiredMarkerStates = [
      for (final entry in plan.entries)
        ...switch (entry) {
          PlannedEntryCluster(:final cluster) => [
            _toClusterMarkerState(cluster, zoomChange.turn),
          ],
          PlannedEntrySingles(:final states) => states,
        },
    ];

    if (!scheduler.isCurrent(token)) return;
    _debugInfoFlow.value = debugInfos;

    if (!await _awaitPrepareExpand(desiredMarkerStates, token)) return;

    final previousClusterMemberCenters = _renderState.clusterMemberCenters;
    // 凸包ポリゴンの更新をアニメーション開始前に確定させる
    // （ポリゴンの描画とマーカーのアニメーションを競合させないため）。
    await onBeforeAnimation?.call(debugInfos);
    final rendered = await components.markerRenderer.updateRenderedMarkers(
      desiredStates: desiredMarkerStates,
      renderer: renderer,
      token: token,
      animateTransitions: animateTransitions,
      previousClusterMemberCenters: previousClusterMemberCenters,
      nextClusterMemberCenters: plan.clusterMemberCenters,
    );
    // 追い越されて途中で止まった回は、置いたマーカーを取り下げているので
    // 画面は計画どおりでない。ここで記録すると、次の回が「範囲も計画も
    // 描き終えている」と判断して何もせず、地図が空のまま残る。
    if (!rendered) {
      _forceNextRender = true;
      return;
    }
    _renderState.commit(plan, cameraPosition, sourceStateVersionSnapshot);
  });

  /// 新しく現れる個別マーカーの準備をアプリ側に任せ、終わるまで待つ。
  ///
  /// 反映を続けてよいとき true。待っている間に新しいカメラ更新に
  /// 追い越されたら false。
  Future<bool> _awaitPrepareExpand(
    List<MarkerState> desiredStates,
    int token,
  ) async {
    final prepare = _prepareExpandCallback;
    if (prepare == null) return true;
    final appearing = [
      for (final state in desiredStates)
        if (!state.id.startsWith(ClusterPlanner.CLUSTER_ID_PREFIX) &&
            !_renderedMarkerEntities.containsKey(state.id))
          state,
    ];
    if (appearing.isEmpty) return true;
    try {
      await prepare(appearing);
    } catch (_) {
      // A failed prepare must not block rendering.
    }
    return components.scheduler.isCurrent(token);
  }

  MarkerState _toClusterMarkerState(PlannedCluster cluster, int turn) {
    final markerCluster = MarkerCluster(
      count: cluster.members.length,
      markerIds: [for (final member in cluster.members) member.id],
    );
    final clusterIcon =
        _clusterIconProviderWithTurn?.call(cluster.members.length, turn) ??
        _clusterIconProvider(cluster.members.length);
    // クラスタのクリックは、条件を満たせばまず spiderfy が受け取り、
    // 受け取らなかったときだけ onClusterClick へ落ちる。
    final clickable = _onClusterClick != null || components.spiderfy.isEnabled;
    return MarkerState(
      id: cluster.id,
      position: cluster.center,
      extra: markerCluster,
      icon: clusterIcon,
      clickable: clickable,
      draggable: false,
      onClick: clickable
          ? (_) {
              if (!components.spiderfy.tryToggle(markerCluster)) {
                _onClusterClick?.call(markerCluster);
              }
            }
          : null,
    );
  }

  MarkerClusterDebugInfo _toDebugInfo(PlannedCluster cluster) =>
      MarkerClusterDebugInfo(
        id: cluster.id,
        center: cluster.center,
        radiusMeters: cluster.radiusMeters,
        count: cluster.members.length,
        cellX: cluster.cell.x,
        cellY: cluster.cell.y,
        hullPoints: cluster.hullPoints,
      );

  static const DEFAULT_CLUSTER_RADIUS_PX = 90.0;
  static const DEFAULT_MIN_CLUSTER_SIZE = 3;
  static const DEFAULT_EXPAND_MARGIN = 0.2;
  static const DEFAULT_TILE_SIZE = 256.0;
  static const DEFAULT_ZOOM_ANIMATION_DURATION_MILLIS = 300;
  static const DEFAULT_CAMERA_DEBOUNCE_MILLIS = 100;
  static const DEFAULT_SPIDERFY_MARKER_SIZE_PX = 52.0;
  static const DEFAULT_SPIDERFY_MARKER_MARGIN_PX = 8.0;

  static MarkerIconInterface DEFAULT_ICON_PROVIDER(int count) =>
      ColorDefaultIcon(label: count.toString());
}
