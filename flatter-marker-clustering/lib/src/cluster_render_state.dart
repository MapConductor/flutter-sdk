import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import 'cluster_planner.dart';

/// [ClusterRenderState.updateClusteringTurn] の結果。
class ZoomChange {
  const ZoomChange({required this.turn, required this.zoomChanged});

  final int turn;
  final bool zoomChanged;
}

/// 前回の再クラスタの結果。次回に再利用するためだけに持つ。
///
/// ここが空だと毎回ゼロから計算することになり、動作は正しいがパンのたびに
/// クラスタ中心が動いてちらつく。[ClusterPlanner] がこれを見て
/// 「動いていないマーカーは前のクラスタに置いたまま」にする。
///
/// 単一の描画ワーカーからのみ触るので同期は要らない。
///
/// android-sdk の `ClusterRenderState.kt` と同じ持ち物。
class ClusterRenderState {
  Map<String, GeoPoint> clusterMemberCenters = const {};
  Map<String, GeoPoint> clusterPositions = const {};
  Map<String, String> assignments = const {};
  GeoRectBounds? coverageBounds;
  int sourceStateVersion = 0;
  Map<String, PositionFingerPrint> sourceFingerprints = const {};
  MapCameraPosition? renderCameraPosition;

  int? _lastZoomKey;
  int _clusteringTurn = 0;

  // 最後に描き終えた計画のズーム。[_lastZoomKey] は再クラスタの入口で進むので、
  // その回が描く前に打ち切られると「ズームは変わっていない」と見えてしまう。
  // カバー範囲が使えるのは、このズームで描き終えているときだけ。
  int? _committedZoomKey;

  /// ズームが変わったかを見て、変わっていれば周回数を進める。
  ///
  /// 周回数はアイコン提供側（`clusterIconProviderWithTurn`）へ渡り、
  /// 「ズームするたびに色を変える」といった表現に使われる。
  /// 小数第 2 位まででズームを丸めるので、わずかな揺れでは進まない。
  ZoomChange updateClusteringTurn(double zoom) {
    final zoomKey = _zoomKey(zoom);
    if (_lastZoomKey == null) {
      _clusteringTurn = 1;
      _lastZoomKey = zoomKey;
      return ZoomChange(turn: _clusteringTurn, zoomChanged: false);
    }
    final zoomChanged = _lastZoomKey != zoomKey;
    if (zoomChanged) {
      _clusteringTurn += 1;
      _lastZoomKey = zoomKey;
    }
    return ZoomChange(turn: _clusteringTurn, zoomChanged: zoomChanged);
  }

  /// このズームの計画を描き終えているか。カバー範囲による早期終了の条件。
  ///
  /// ズームの変わった再クラスタが描く前に追い越されると、次の回は
  /// 「ズームは変わっていない」と判断する。前のズームのカバー範囲は広いので
  /// ビューポートが収まり、ここを見ないと何も描かずに終わってしまう。
  bool isCommittedAt(double zoom) => _committedZoomKey == _zoomKey(zoom);

  /// [ClusterPlanner] に渡す形で取り出す。
  ClusterPlanCache toPlanCache() => ClusterPlanCache(
    assignments: assignments,
    clusterPositions: clusterPositions,
    coverageBounds: coverageBounds,
    sourceFingerprints: sourceFingerprints,
  );

  /// 計画の結果を次回のキャッシュとして取り込む。
  void commit(
    ClusterPlan plan,
    MapCameraPosition cameraPosition,
    int sourceStateVersion,
  ) {
    clusterMemberCenters = plan.clusterMemberCenters;
    clusterPositions = plan.clusterPositions;
    assignments = plan.assignments;
    coverageBounds = plan.coverageBounds.isEmpty ? null : plan.coverageBounds;
    sourceFingerprints = plan.sourceFingerprints;
    renderCameraPosition = cameraPosition;
    _committedZoomKey = _zoomKey(cameraPosition.zoom);
    this.sourceStateVersion = sourceStateVersion;
  }

  void reset() {
    clusterMemberCenters = const {};
    clusterPositions = const {};
    assignments = const {};
    coverageBounds = null;
    sourceStateVersion = 0;
    sourceFingerprints = const {};
    renderCameraPosition = null;
    _lastZoomKey = null;
    _committedZoomKey = null;
    _clusteringTurn = 0;
  }

  int _zoomKey(double zoom) => (zoom * _ZOOM_KEY_SCALE).round();

  static const _ZOOM_KEY_SCALE = 100.0;
}
