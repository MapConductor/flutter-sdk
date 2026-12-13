import 'dart:async';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import 'marker_cluster.dart';
import 'marker_cluster_strategy.dart';

// 凸包デバッグポリゴンの見た目。設定可能にしていないのは、公開 API に出して
// いるデバッグ用のつまみが `debugHullPolygons` だけのため。
const _DEBUG_HULL_STROKE_WIDTH = 2.0;
const _DEBUG_HULL_STROKE_ALPHA = 0.8;
const _DEBUG_HULL_FILL_ALPHA = 0.18;

/// `debugHullPolygons` が有効なとき、各クラスタの凸包をポリゴンとして描く。
///
/// どのマーカーがどのクラスタに入ったかを目で確かめるための開発用表示で、
/// クラスタリングの動作そのものには影響しない。android-sdk の
/// `DebugHullPolygonEffects` の Flutter 版: ポリゴンはアニメーションの前に
/// （ストラテジの `onBeforeAnimation` で）content を走らせ直して反映する。
class DebugHullPolygonEffects {
  DebugHullPolygonEffects({
    required MarkerClusterStrategy<Object?> strategy,
    required Future<void> Function() invalidate,
  }) : _strategy = strategy,
       _invalidate = invalidate;

  final MarkerClusterStrategy<Object?> _strategy;
  final Future<void> Function() _invalidate;
  bool _enabled = false;
  List<PolygonState> _hulls = const [];

  /// [MarkerClusterGroupState.debugHullPolygons] の現在値。
  set enabled(bool value) {
    if (value == _enabled) return;
    _enabled = value;
    if (value) {
      _strategy.onBeforeAnimation = (infos) {
        _hulls = _toPolygonStates(infos);
        return _invalidate();
      };
      _hulls = _toPolygonStates(_strategy.debugInfoFlow.value);
      // 有効にした直後は、カバー範囲のキャッシュではなく現在のカメラ位置に
      // 対応したポリゴンを出したいので、再計算を強制する。
      _strategy.forceRender();
    } else {
      _strategy.onBeforeAnimation = null;
      _hulls = const [];
    }
    unawaited(_invalidate());
  }

  void emit(MapViewScope scope) {
    if (_enabled) scope.polygons(_hulls);
  }

  void dispose() {
    _strategy.onBeforeAnimation = null;
    _hulls = const [];
  }
}

List<PolygonState> _toPolygonStates(List<MarkerClusterDebugInfo> debugInfos) {
  final colorsByCell = _assignDistinctDebugColors(debugInfos);
  return [
    for (final info in debugInfos)
      if (info.hullPoints.length >= 3)
        () {
          final base =
              colorsByCell[(info.cellX, info.cellY)] ?? const Color(0xFFFF00FF);
          return PolygonState(
            id: 'cluster-hull-${info.id}',
            points: info.hullPoints,
            strokeColor: base.withValues(alpha: _DEBUG_HULL_STROKE_ALPHA),
            strokeWidth: _DEBUG_HULL_STROKE_WIDTH,
            fillColor: base.withValues(alpha: _DEBUG_HULL_FILL_ALPHA),
            geodesic: false,
            zIndex: 9,
          );
        }(),
  ];
}

/// Java's `String.hashCode`, so that a cluster gets the colour it gets on
/// Android.
int _javaHashCode(String value) {
  var hash = 0;
  for (final unit in value.codeUnits) {
    hash = (31 * hash + unit) & 0xFFFFFFFF;
  }
  return hash;
}

/// 隣り合うクラスタが同じ色にならないように色を割り当てる。
///
/// 単純にハッシュで選ぶと隣同士が同色になり、どこが境目か分からなくなる。
/// セル座標順に見て、8 近傍で使われていない色を選ぶ。
Map<(int, int), Color> _assignDistinctDebugColors(
  List<MarkerClusterDebugInfo> infos,
) {
  if (infos.isEmpty) return const {};

  const palette = [
    Color(0xFFE53935), // red
    Color(0xFFD81B60), // pink
    Color(0xFF8E24AA), // purple
    Color(0xFF5E35B1), // deep purple
    Color(0xFF3949AB), // indigo
    Color(0xFF1E88E5), // blue
    Color(0xFF039BE5), // light blue
    Color(0xFF00ACC1), // cyan
    Color(0xFF00897B), // teal
    Color(0xFF43A047), // green
    Color(0xFF7CB342), // light green
    Color(0xFFFDD835), // yellow
    Color(0xFFFFB300), // amber
    Color(0xFFFB8C00), // orange
  ];

  final result = <(int, int), Color>{};
  final sorted = List.of(infos)
    ..sort((a, b) {
      final byX = a.cellX.compareTo(b.cellX);
      return byX != 0 ? byX : a.cellY.compareTo(b.cellY);
    });

  Set<Color> neighborColors((int, int) key) {
    final used = <Color>{};
    for (var dx = -1; dx <= 1; dx++) {
      for (var dy = -1; dy <= 1; dy++) {
        if (dx == 0 && dy == 0) continue;
        final c = result[(key.$1 + dx, key.$2 + dy)];
        if (c != null) used.add(c);
      }
    }
    return used;
  }

  for (final info in sorted) {
    final key = (info.cellX, info.cellY);
    final used = neighborColors(key);
    final start = (_javaHashCode(info.id) & 0x7fffffff) % palette.length;
    Color? chosen;
    for (var i = 0; i < palette.length; i++) {
      final candidate = palette[(start + i) % palette.length];
      if (!used.contains(candidate)) {
        chosen = candidate;
        break;
      }
    }
    result[key] = chosen ?? palette[start];
  }

  return result;
}
