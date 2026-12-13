import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import 'cluster_builder.dart';
import 'cluster_geometry.dart';
import 'cluster_marker_animator.dart';
import 'cluster_marker_renderer.dart';
import 'cluster_planner.dart';
import 'cluster_render_scheduler.dart';
import 'spiderfy_controller.dart';
import 'spiderfy_layout.dart';

/// [MarkerClusterStrategy] が使う内部部品の組み立て。
///
/// 部品どうしはコンストラクタで注入し合う（[ClusterBuilder] は
/// [ClusterGeometry] を、[ClusterMarkerRenderer] は [ClusterMarkerAnimator] を
/// 受け取る、など）。その配線をストラテジ本体から切り離しておくことで、
/// 本体は段取りだけを持つ。
///
/// 差し替えは [ClusterComponentsOverrides] から行う。**公開コンストラクタには
/// 出していない**。android-sdk の `ClusterComponents.kt` と同じ。
class ClusterComponents<ActualMarker> {
  ClusterComponents({
    required HexGeocellInterface geocell,
    required double clusterRadiusPx,
    required int minClusterSize,
    required double tileSize,
    required int cameraIdleDebounceMillis,
    required int zoomAnimationDurationMillis,
    required double? spiderfyMinZoom,
    required double spiderfyMarkerSizePx,
    required double spiderfyMarkerMarginPx,
    required Future<void> Function(List<MarkerState>)? prepareExpand,
    required void Function(bool)? onSpiderfyChange,
    required MarkerManager<ActualMarker> markerManager,
    required Map<String, MarkerEntityInterface<ActualMarker>>
    renderedMarkerEntities,
    required MarkerIconInterface defaultMarkerIcon,
    required ClusterRenderCallback<ActualMarker> onRender,
    required MarkerState? Function(String) sourceStateProvider,
    required ClusterComponentsOverrides<ActualMarker>? overrides,
  }) {
    geometry = overrides?.geometry ?? ClusterGeometry(geocell);
    builder =
        overrides?.builder ??
        ClusterBuilder(
          geometry: geometry,
          clusterRadiusPx: clusterRadiusPx,
          tileSize: tileSize,
        );
    planner =
        overrides?.planner ??
        ClusterPlanner(
          geometry: geometry,
          builder: builder,
          minClusterSize: minClusterSize,
        );
    scheduler = ClusterRenderScheduler<ActualMarker>(
      geometry: geometry,
      debounceMillis: cameraIdleDebounceMillis,
      onRender: onRender,
    );
    animator =
        overrides?.animator ??
        ClusterMarkerAnimator<ActualMarker>(
          geometry: geometry,
          markerManager: markerManager,
          renderedMarkerEntities: renderedMarkerEntities,
          defaultMarkerIcon: defaultMarkerIcon,
          isCurrent: (token) => scheduler.isCurrent(token),
        );
    markerRenderer = ClusterMarkerRenderer<ActualMarker>(
      geometry: geometry,
      animator: animator,
      markerManager: markerManager,
      renderedMarkerEntities: renderedMarkerEntities,
      defaultMarkerIcon: defaultMarkerIcon,
      zoomAnimationDurationMillis: zoomAnimationDurationMillis,
      isCurrent: (token) => scheduler.isCurrent(token),
    );
    spiderfy = SpiderfyController<ActualMarker>(
      geometry: geometry,
      layout: overrides?.spiderfyLayout ?? SpiderfyLayout(),
      markerManager: markerManager,
      renderedMarkerEntities: renderedMarkerEntities,
      defaultMarkerIcon: defaultMarkerIcon,
      minZoom: spiderfyMinZoom,
      markerSizePx: spiderfyMarkerSizePx,
      markerMarginPx: spiderfyMarkerMarginPx,
      prepareExpand: prepareExpand,
      onChange: onSpiderfyChange,
      cameraProvider: () => scheduler.lastCameraPosition,
      rendererProvider: () => scheduler.lastRenderer,
      sourceStateProvider: sourceStateProvider,
    );
  }

  late final ClusterGeometry geometry;
  late final ClusterBuilder builder;
  late final ClusterPlanner planner;
  late final ClusterRenderScheduler<ActualMarker> scheduler;
  late final ClusterMarkerAnimator<ActualMarker> animator;
  late final ClusterMarkerRenderer<ActualMarker> markerRenderer;
  late final SpiderfyController<ActualMarker> spiderfy;
}

/// 差し替えたい部品だけを入れる。null のものは既定の実装が使われる。
/// android-sdk の `ClusterComponents.Overrides`（入れ子のクラス）。
///
/// [ClusterRenderScheduler] / [ClusterMarkerRenderer] / [SpiderfyController]
/// はストラテジ本体の状態と密に結びついているため差し替え対象から外してある。
class ClusterComponentsOverrides<ActualMarker> {
  const ClusterComponentsOverrides({
    this.geometry,
    this.builder,
    this.planner,
    this.animator,
    this.spiderfyLayout,
  });

  final ClusterGeometry? geometry;
  final ClusterBuilder? builder;
  final ClusterPlanner? planner;
  final ClusterMarkerAnimator<ActualMarker>? animator;
  final SpiderfyLayout? spiderfyLayout;
}
