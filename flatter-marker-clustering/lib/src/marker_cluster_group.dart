import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import 'marker_cluster.dart';
import 'marker_cluster_group_state.dart';
import 'marker_cluster_strategy.dart';
import 'marker_rendering_group.dart';

const _DEFAULT_CLUSTER_RADIUS_STROKE_COLOR = Color(0xFFFF0000);
const _DEFAULT_CLUSTER_RADIUS_STROKE_WIDTH = 1.0;
const _DEFAULT_CLUSTER_RADIUS_FILL_COLOR = Color(0x00000000);

/// 近くのマーカーを 1 つにまとめて描くグループ。android-sdk の
/// `MapViewScope.MarkerClusterGroup` composable。
///
/// 実際のクラスタリングは [MarkerClusterStrategy] が行い、ここは地図の
/// content の入口として、状態の記憶とデバッグ表示・spiderfy の脚の配線を
/// まとめる。
///
/// ```kotlin
/// MapView(state) {
///     MarkerClusterGroup(state = clusterState, markers = markers)
///     MarkerClusterGroup(clusterRadiusPx = 80.0) { Marker(a); Marker(b) }
/// }
/// ```
/// ```dart
/// MapLibreMapView(state: state, content: (scope) {
///   scope.markerClusterGroup(state: clusterState, markers: markers);
///   scope.markerClusterGroup(clusterRadiusPx: 80, content: (group) {
///     group.marker(a);
///     group.marker(b);
///   });
/// });
/// ```
///
/// Kotlin の 4 つのオーバーロードは 1 つの関数にまとめてある:
///
/// * [state] を渡すと Kotlin の `MarkerClusterGroup(state = …)`。そのときは
///   個別の設定引数を使わない（Kotlin のそのオーバーロードには無い）。
/// * [state] を省くと設定引数の版で、Kotlin の `remember(…) { MarkerClusterGroupState(…) }`
///   にあたる状態をグループが持ち、再ビルドのたびに値を書き写す。
/// * [markers] と [content] はどちらも使える（Kotlin の `Markers(markers)`
///   の後に `content()`）。[content] の中の `marker` / `markers` はこの
///   グループへ入り、それ以外（ポリラインなど）は地図へそのまま入る。
///
/// グループの寿命は Compose の呼び出し位置にあたる「同じ content の中で
/// 何番目の markerClusterGroup か」で決まる。条件付きで出し入れするときは
/// [key] で識別子を与える（Compose の `key(…)`）。content から消えた
/// グループは地図から外れる（コントローラ、層、マーカー）。
///
/// [clusterRadiusStrokeColor] / [clusterRadiusStrokeWidth] /
/// [clusterRadiusFillColor] / [debugIncludeRenderCount] は android-sdk と
/// 同じく受け取るだけで使わない。
extension MarkerClusterGroupScope on MapViewScope {
  void markerClusterGroup({
    MarkerClusterGroupState? state,
    List<MarkerState> markers = const [],
    bool trackMarkerUpdates = true,
    double clusterRadiusPx = MarkerClusterStrategy.DEFAULT_CLUSTER_RADIUS_PX,
    int minClusterSize = MarkerClusterStrategy.DEFAULT_MIN_CLUSTER_SIZE,
    double expandMargin = MarkerClusterStrategy.DEFAULT_EXPAND_MARGIN,
    MarkerIconInterface Function(int) clusterIconProvider =
        MarkerClusterStrategy.DEFAULT_ICON_PROVIDER,
    void Function(MarkerCluster)? onClusterClick,
    Future<void> Function(List<MarkerState>)? prepareExpand,
    double? spiderfyMinZoom,
    double spiderfyMarkerSizePx =
        MarkerClusterStrategy.DEFAULT_SPIDERFY_MARKER_SIZE_PX,
    double spiderfyMarkerMarginPx =
        MarkerClusterStrategy.DEFAULT_SPIDERFY_MARKER_MARGIN_PX,
    Color spiderfyLegColor = DEFAULT_SPIDERFY_LEG_COLOR,
    double spiderfyLegWidth = DEFAULT_SPIDERFY_LEG_WIDTH,
    void Function(bool)? onSpiderfyChange,
    Color clusterRadiusStrokeColor = _DEFAULT_CLUSTER_RADIUS_STROKE_COLOR,
    double clusterRadiusStrokeWidth = _DEFAULT_CLUSTER_RADIUS_STROKE_WIDTH,
    Color clusterRadiusFillColor = _DEFAULT_CLUSTER_RADIUS_FILL_COLOR,
    bool enableZoomAnimation = false,
    bool enablePanAnimation = false,
    int zoomAnimationDurationMillis =
        MarkerClusterStrategy.DEFAULT_ZOOM_ANIMATION_DURATION_MILLIS,
    bool debugIncludeRenderCount = false,
    bool debugHullPolygons = false,
    int cameraIdleDebounceMillis =
        MarkerClusterStrategy.DEFAULT_CAMERA_DEBOUNCE_MILLIS,
    double tileSize = MarkerClusterStrategy.DEFAULT_TILE_SIZE,
    Object? key,
    void Function(MapViewScope scope)? content,
  }) {
    final groupScope = _MarkerClusterGroupContentScope(this)..markers(markers);
    content?.call(groupScope);
    contribute(
      MarkerClusterGroupContribution(
        key: key,
        state: state,
        markers: groupScope.collected,
        trackMarkerUpdates: trackMarkerUpdates,
        parameterState: (existing) {
          final next = existing ?? MarkerClusterGroupState();
          next
            ..clusterRadiusPx = clusterRadiusPx
            ..minClusterSize = minClusterSize
            ..expandMargin = expandMargin
            ..clusterIconProvider = clusterIconProvider
            ..onClusterClick = onClusterClick
            ..prepareExpand = prepareExpand
            ..spiderfyMinZoom = spiderfyMinZoom
            ..spiderfyMarkerSizePx = spiderfyMarkerSizePx
            ..spiderfyMarkerMarginPx = spiderfyMarkerMarginPx
            ..spiderfyLegColor = spiderfyLegColor
            ..spiderfyLegWidth = spiderfyLegWidth
            ..onSpiderfyChange = onSpiderfyChange
            ..enableZoomAnimation = enableZoomAnimation
            ..enablePanAnimation = enablePanAnimation
            ..zoomAnimationDurationMillis = zoomAnimationDurationMillis
            ..debugHullPolygons = debugHullPolygons
            ..cameraIdleDebounceMillis = cameraIdleDebounceMillis
            ..tileSize = tileSize;
          return next;
        },
      ),
    );
  }
}

/// One `markerClusterGroup` declaration. Its live part is a
/// [MarkerRenderingGroup].
class MarkerClusterGroupContribution extends MapContentContribution {
  MarkerClusterGroupContribution({
    super.key,
    required this.state,
    required this.markers,
    required this.trackMarkerUpdates,
    required MarkerClusterGroupState Function(MarkerClusterGroupState?)
    parameterState,
  }) : _parameterState = parameterState;

  final MarkerClusterGroupState? state;
  final List<MarkerState> markers;
  final bool trackMarkerUpdates;
  final MarkerClusterGroupState Function(MarkerClusterGroupState?)
  _parameterState;

  /// The state of the parameter form, reusing [existing] when there is one.
  MarkerClusterGroupState parameterState(MarkerClusterGroupState? existing) =>
      _parameterState(existing);

  @override
  MapContentEffect createEffect(MapContentContext context) =>
      MarkerRenderingGroup(context);
}

/// The scope a group's `content` runs in: Kotlin provides the group's
/// `LocalMarkerCollector` there, so markers go to the group and every other
/// overlay to the map.
class _MarkerClusterGroupContentScope extends ForwardingMapViewScope {
  _MarkerClusterGroupContentScope(super.parent);

  final collected = <MarkerState>[];

  @override
  void marker(MarkerState state) => collected.add(state);

  /// The callbacks are kept as android's `Markers(...)` inside a group keeps
  /// them: the group's markers go to the group, not to the map's collector.
  @override
  void markers(
    Iterable<MarkerState> states, {
    void Function(int total)? onAddStart,
    void Function(int added, int total)? onAddProgress,
    void Function(int total)? onAddEnd,
    Object? progressKey,
  }) =>
      collected.addAll(declared.progress(
          OverlayKind.Marker,
          states,
          AddProgressCallbacks(
              onAddStart: onAddStart,
              onAddProgress: onAddProgress,
              onAddEnd: onAddEnd),
          progressKey));
}
