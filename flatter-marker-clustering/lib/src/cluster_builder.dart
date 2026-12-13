import 'dart:collection';
import 'dart:math' as math;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import 'cluster_geometry.dart';

/// クラスタリング格子のセル座標。
class ClusterCell {
  const ClusterCell({required this.x, required this.y});

  final int x;
  final int y;

  @override
  bool operator ==(Object other) =>
      other is ClusterCell && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'ClusterCell(x=$x, y=$y)';
}

/// 格子セル 1 つ分のまとまり。[ClusterBuilder.mergeClusters] の入力。
class ClusterCandidate {
  ClusterCandidate({
    required this.cell,
    required this.center,
    required this.members,
  });

  final ClusterCell cell;
  final GeoPoint center;
  final List<MarkerState> members;
}

/// 近傍セルを吸収したあとのまとまり。[ClusterBuilder.mergeClusters] の出力。
class MergedCluster {
  const MergedCluster({required this.center, required this.members});

  final GeoPoint center;
  final List<MarkerState> members;
}

/// 「どのマーカーを 1 つのクラスタにまとめるか」を決める部分。
///
/// 状態を持たず、渡された候補だけから結果を決める。カメラや描画の都合は
/// [MarkerClusterStrategy] と [ClusterPlanner] 側にあり、ここには入れない。
///
/// android-sdk の `ClusterBuilder.kt` と同じ計算。結果が一致していることが
/// 前提なので、しきい値や順序を変えるときは必ず両方とも直すこと。
class ClusterBuilder {
  ClusterBuilder({
    required ClusterGeometry geometry,
    required double clusterRadiusPx,
    required double tileSize,
  }) : _geometry = geometry,
       _clusterRadiusPx = clusterRadiusPx,
       _tileSize = tileSize;

  final ClusterGeometry _geometry;
  final double _clusterRadiusPx;
  final double _tileSize;

  /// ズームに応じて実効クラスタ半径を縮める。
  ///
  /// 低ズームでは画面上の固定半径が数百 km に相当してしまい、まとめすぎに
  /// 見える。半径はタイル座標（256 = 1 タイル）の px で、Flutter の論理 px と
  /// 同じ尺度。
  double effectiveClusterRadiusPx(double zoom) {
    final scale = (zoom / _RADIUS_REFERENCE_ZOOM).clamp(_RADIUS_MIN_SCALE, 1.0);
    return math.max(_RADIUS_MIN_PX, _clusterRadiusPx * scale);
  }

  String buildClusterId(ClusterCell cell, double zoom) =>
      'cluster_${zoom.round()}_${cell.x}_${cell.y}';

  /// マーカー 1 件が属する格子セルを返す。
  ClusterCell cellOf(GeoPoint position, double zoom, double effectiveRadiusPx) {
    final (x, y) = _geometry.projectToPixel(position, zoom, _tileSize);
    return ClusterCell(
      x: (x / effectiveRadiusPx).floor(),
      y: (y / effectiveRadiusPx).floor(),
    );
  }

  /// 近い候補どうしをまとめる。
  ///
  /// 連鎖的な併合（A-B が近く B-C が近いだけで A-C まで 1 つになる）を
  /// 避けるため、種となる候補の半径に入るものだけを貪欲に吸収する。
  List<MergedCluster> mergeClusters(
    List<ClusterCandidate> candidates,
    double zoom,
    double clusterRadiusPx,
  ) {
    if (candidates.isEmpty) return const [];
    final indexByCell = HashMap<ClusterCell, int>();
    for (var index = 0; index < candidates.length; index++) {
      indexByCell[candidates[index].cell] = index;
    }
    final visited = List<bool>.filled(candidates.length, false);
    final merged = <MergedCluster>[];

    for (var i = 0; i < candidates.length; i++) {
      if (visited[i]) continue;
      visited[i] = true;

      final seed = candidates[i];
      final seedCenter = seed.center;
      final seedMetersPerPixel = _geometry.metersPerPixel(
        seedCenter,
        zoom,
        _tileSize,
      );

      final members = <MarkerState>[...seed.members];

      // Because candidates are bucketed into ClusterCell grids of size
      // `clusterRadiusPx`, any candidate within the merge distance must be in
      // the same cell or one of the 8 neighbors.
      for (var dx = -1; dx <= 1; dx++) {
        for (var dy = -1; dy <= 1; dy++) {
          final neighborIndex =
              indexByCell[ClusterCell(
                x: seed.cell.x + dx,
                y: seed.cell.y + dy,
              )];
          if (neighborIndex == null) continue;
          if (visited[neighborIndex]) continue;

          final neighborCenter = candidates[neighborIndex].center;
          final neighborMetersPerPixel = _geometry.metersPerPixel(
            neighborCenter,
            zoom,
            _tileSize,
          );
          final thresholdMeters =
              clusterRadiusPx *
              math.max(seedMetersPerPixel, neighborMetersPerPixel);
          final distanceMeters = Spherical.computeDistanceBetween(
            seedCenter,
            neighborCenter,
          );
          if (distanceMeters <= thresholdMeters) {
            visited[neighborIndex] = true;
            members.addAll(candidates[neighborIndex].members);
          }
        }
      }

      final center = selectDenseCenter(members, zoom, clusterRadiusPx);
      merged.add(MergedCluster(center: center, members: members));
    }

    return merged;
  }

  /// まとまりの中で最も密なところにいるメンバーの位置を返す。
  ///
  /// 単純な平均だと、外れ値ひとつでクラスタの見かけ上の中心が誰もいない
  /// 場所へ動く。格子で粗く数えてから上位セルの中だけを総当たりするので、
  /// メンバー数に対して線形。
  GeoPoint selectDenseCenter(
    List<MarkerState> members,
    double zoom,
    double clusterRadiusPx,
  ) {
    if (members.isEmpty) {
      return const GeoPoint.fromLatLong(0.0, 0.0);
    }
    if (members.length == 1) {
      return GeoPoint.from(members[0].position);
    }

    final points = [
      for (final member in members)
        () {
          final (x, y) = _geometry.projectToPixel(
            member.position,
            zoom,
            _tileSize,
          );
          return _PixelPoint(member: member, x: x, y: y);
        }(),
    ];
    final cellSize = clusterRadiusPx;
    // Insertion-ordered like Kotlin's linkedMapOf.
    final cellMap = <_CellKey, List<_PixelPoint>>{};
    for (final point in points) {
      final key = _CellKey(
        x: (point.x / cellSize).floor(),
        y: (point.y / cellSize).floor(),
      );
      (cellMap[key] ??= []).add(point);
    }

    // Stable, like Kotlin's sortedByDescending.
    final sortedCells = cellMap.entries.toList();
    _stableSortBy(sortedCells, (a, b) => b.value.length - a.value.length);
    final candidates = sortedCells
        .take(_MAX_DENSE_CELLS)
        .expand((entry) => entry.value)
        .take(_MAX_DENSE_CANDIDATES)
        .toList();

    final radiusSq = cellSize * cellSize;
    var bestPoint = candidates.isNotEmpty ? candidates.first : points.first;
    var bestNeighborCount = -1;
    var bestTotalDistance = double.maxFinite;
    for (final candidate in candidates) {
      var neighborCount = 0;
      var totalDistance = 0.0;
      for (var dx = -1; dx <= 1; dx++) {
        for (var dy = -1; dy <= 1; dy++) {
          final key = _CellKey(
            x: (candidate.x / cellSize).floor() + dx,
            y: (candidate.y / cellSize).floor() + dy,
          );
          final neighbors = cellMap[key];
          if (neighbors == null) continue;
          for (final other in neighbors) {
            final dxp = candidate.x - other.x;
            final dyp = candidate.y - other.y;
            final distSq = dxp * dxp + dyp * dyp;
            if (distSq <= radiusSq) {
              neighborCount += 1;
              totalDistance += math.sqrt(distSq);
            }
          }
        }
      }
      if (neighborCount > bestNeighborCount ||
          (neighborCount == bestNeighborCount &&
              totalDistance < bestTotalDistance)) {
        bestNeighborCount = neighborCount;
        bestTotalDistance = totalDistance;
        bestPoint = candidate;
      }
    }

    return GeoPoint.from(bestPoint.member.position);
  }

  static const _RADIUS_REFERENCE_ZOOM = 10.0;
  static const _RADIUS_MIN_SCALE = 0.35;
  static const _RADIUS_MIN_PX = 18.0;
  static const _MAX_DENSE_CELLS = 4;
  static const _MAX_DENSE_CANDIDATES = 50;
}

class _PixelPoint {
  const _PixelPoint({required this.member, required this.x, required this.y});

  final MarkerState member;
  final double x;
  final double y;
}

class _CellKey {
  const _CellKey({required this.x, required this.y});

  final int x;
  final int y;

  @override
  bool operator ==(Object other) =>
      other is _CellKey && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}

/// Dart's [List.sort] is not stable; Kotlin's sorts are.
void _stableSortBy<T>(List<T> list, int Function(T, T) compare) {
  final indexed = [for (var i = 0; i < list.length; i++) (i, list[i])];
  indexed.sort((a, b) {
    final result = compare(a.$2, b.$2);
    return result != 0 ? result : a.$1 - b.$1;
  });
  for (var i = 0; i < list.length; i++) {
    list[i] = indexed[i].$2;
  }
}
