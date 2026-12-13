import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import 'cluster_builder.dart';
import 'cluster_geometry.dart';

/// 位置だけの指紋。前回の描画からマーカーが動いたかを見るために使う。
///
/// マーカー全体を見る `MarkerFingerPrint` とは別物で、あちらは
/// 「作り直しが要るか」を、こちらは「クラスタの再計算が要るか」を決める。
///
/// android-sdk は緯度経度のビット列（`doubleToLongBits`）を持つ。Dart では
/// Web でも動く値そのものの比較にしている（違うのは 0.0 と -0.0、NaN だけ）。
class PositionFingerPrint {
  const PositionFingerPrint({required this.latBits, required this.lonBits});

  factory PositionFingerPrint.from(GeoPointInterface position) =>
      PositionFingerPrint(
        latBits: position.latitude,
        lonBits: position.longitude,
      );

  final double latBits;
  final double lonBits;

  @override
  bool operator ==(Object other) =>
      other is PositionFingerPrint &&
      other.latBits == latBits &&
      other.lonBits == lonBits;

  @override
  int get hashCode => Object.hash(latBits, lonBits);
}

/// 1 つのクラスタとして描くと決まったまとまり。
class PlannedCluster {
  const PlannedCluster({
    required this.id,
    required this.center,
    required this.members,
    required this.radiusMeters,
    required this.cell,
    required this.hullPoints,
  });

  final String id;
  final GeoPoint center;
  final List<MarkerState> members;
  final double radiusMeters;
  final ClusterCell cell;
  final List<GeoPointInterface> hullPoints;
}

/// 計画の 1 要素。**元の並び順を保つため**にクラスタと素通しを 1 つの列で持つ。
///
/// 並び順は描画側の追加順になり、プロバイダによっては重なり順に影響する。
/// クラスタだけ・素通しだけを別々のリストにすると順序が変わってしまう。
sealed class PlannedEntry {
  const PlannedEntry();
}

/// クラスタとして 1 つのマーカーで描くもの。android-sdk の
/// `PlannedEntry.Cluster`。
final class PlannedEntryCluster extends PlannedEntry {
  const PlannedEntryCluster(this.cluster);

  final PlannedCluster cluster;
}

/// [MarkerClusterStrategy] の minClusterSize に満たず、そのまま描くもの。
/// android-sdk の `PlannedEntry.Singles`。
final class PlannedEntrySingles extends PlannedEntry {
  const PlannedEntrySingles(this.states);

  final List<MarkerState> states;
}

/// [ClusterPlanner.plan] の結果一式。
class ClusterPlan {
  ClusterPlan({
    required this.entries,
    required this.clusterMemberCenters,
    required this.clusterPositions,
    required this.assignments,
    required this.coverageBounds,
    required this.sourceFingerprints,
  });

  final List<PlannedEntry> entries;
  final Map<String, GeoPoint> clusterMemberCenters;
  final Map<String, GeoPoint> clusterPositions;
  final Map<String, String> assignments;
  final GeoRectBounds coverageBounds;
  final Map<String, PositionFingerPrint> sourceFingerprints;
}

/// 前回の描画結果のうち、今回の計算で再利用するもの。
class ClusterPlanCache {
  ClusterPlanCache({
    required this.assignments,
    required this.clusterPositions,
    required this.coverageBounds,
    required this.sourceFingerprints,
  });

  final Map<String, String> assignments;
  final Map<String, GeoPoint> clusterPositions;
  final GeoRectBounds? coverageBounds;
  final Map<String, PositionFingerPrint> sourceFingerprints;
}

/// 「今の画面に何をどう描くか」を決める部分。マーカーの状態から計画を作る
/// だけで、描画も状態の書き換えもしない。
///
/// 前回の割り当てをできるだけ再利用するのが要点で、これが無いとパンのたびに
/// クラスタの中心が微妙に動いてちらつく。動いていないマーカーは前回の
/// クラスタに置いたまま、新しく入ってきたものだけを [ClusterBuilder] にかける。
///
/// android-sdk の `ClusterPlanner.kt` と同じ手順。Kotlin の
/// `ensureActive()`（コルーチンの取り消し点）は Dart では要らない。古い計画は
/// 呼び出し側がトークンで捨てる。
class ClusterPlanner {
  ClusterPlanner({
    required ClusterGeometry geometry,
    required ClusterBuilder builder,
    required int minClusterSize,
  }) : _geometry = geometry,
       _builder = builder,
       _minClusterSize = minClusterSize;

  final ClusterGeometry _geometry;
  final ClusterBuilder _builder;
  final int _minClusterSize;

  Future<ClusterPlan> plan({
    required Iterable<MarkerState> sourceStates,
    required GeoRectBounds expandedBounds,
    required double zoom,
    required double effectiveRadiusPx,
    required bool zoomChanged,
    required double tileSize,
    required ClusterPlanCache cache,
  }) async {
    final currentFingerprints = <String, PositionFingerPrint>{};
    final cachedMarkers = <MarkerState>[];
    final newMarkers = <MarkerState>[];

    // ズームが変わったときに前回の割り当てを捨てるのは呼び出し側の責任
    // （[ClusterRenderState.assignments] を空にしてから渡す）。ここで
    // 握りつぶすと、計画が途中で打ち切られたときに捨て損ねる。
    final assignments = cache.assignments;

    for (final state in sourceStates) {
      if (!_geometry.containsInViewport(expandedBounds, state.position, zoom)) {
        continue;
      }

      final fp = PositionFingerPrint.from(state.position);
      currentFingerprints[state.id] = fp;
      final previous = cache.sourceFingerprints[state.id];
      final movedSinceLastRender = previous == null || previous != fp;

      if (!zoomChanged &&
          _geometry.containsInViewport(
            cache.coverageBounds,
            state.position,
            zoom,
          ) &&
          assignments.containsKey(state.id) &&
          !movedSinceLastRender) {
        cachedMarkers.add(state);
      } else {
        newMarkers.add(state);
      }
    }

    final cachedClusterGroups = <String, List<MarkerState>>{};
    final cachedMarkerGroups = <String, List<MarkerState>>{};
    for (final marker in cachedMarkers) {
      final clusterId = assignments[marker.id];
      if (clusterId != null && clusterId.startsWith(CLUSTER_ID_PREFIX)) {
        (cachedClusterGroups[clusterId] ??= []).add(marker);
      } else {
        final key = clusterId ?? marker.id;
        (cachedMarkerGroups[key] ??= []).add(marker);
      }
    }

    final clustered = <ClusterCell, List<MarkerState>>{};
    for (final state in newMarkers) {
      final cell = _builder.cellOf(
        GeoPoint.from(state.position),
        zoom,
        effectiveRadiusPx,
      );
      (clustered[cell] ??= []).add(state);
    }
    final sortedEntries = clustered.entries.toList()
      ..sort((a, b) {
        final byX = a.key.x.compareTo(b.key.x);
        return byX != 0 ? byX : a.key.y.compareTo(b.key.y);
      });
    final candidates = <ClusterCandidate>[
      for (final entry in sortedEntries)
        if (entry.value.isNotEmpty)
          ClusterCandidate(
            cell: entry.key,
            center: GeoPoint.from(entry.value.first.position),
            members: List.of(entry.value),
          ),
    ];
    final mergedClusters = _builder.mergeClusters(
      candidates,
      zoom,
      effectiveRadiusPx,
    );

    final finalMergedClusters = _absorbCachedClusters(
      mergedClusters: mergedClusters,
      cachedClusterGroups: cachedClusterGroups,
      cachedMarkerGroups: cachedMarkerGroups,
      cachedClusterPositions: cache.clusterPositions,
      zoom: zoom,
      effectiveRadiusPx: effectiveRadiusPx,
      tileSize: tileSize,
    );

    return _buildPlan(
      finalMergedClusters: finalMergedClusters,
      zoom: zoom,
      effectiveRadiusPx: effectiveRadiusPx,
      currentFingerprints: currentFingerprints,
    );
  }

  /// 新しく計算したまとまりを、位置が近い前回のクラスタへ吸収させる。
  ///
  /// 吸収できたものは**前回の中心をそのまま使う**。メンバーが変わっていない
  /// のに中心だけ動くと、パンのたびにクラスタマーカーが小刻みに揺れて
  /// 見えるため。
  List<MergedCluster> _absorbCachedClusters({
    required List<MergedCluster> mergedClusters,
    required Map<String, List<MarkerState>> cachedClusterGroups,
    required Map<String, List<MarkerState>> cachedMarkerGroups,
    required Map<String, GeoPoint> cachedClusterPositions,
    required double zoom,
    required double effectiveRadiusPx,
    required double tileSize,
  }) {
    final result = <MergedCluster>[];
    final usedCachedClusters = <String>{};

    for (final merged in mergedClusters) {
      var mergedWithCached = false;
      final newCenter = merged.center;

      for (final MapEntry(key: cachedClusterId, value: cachedMembers)
          in cachedClusterGroups.entries) {
        if (mergedWithCached || usedCachedClusters.contains(cachedClusterId)) {
          continue;
        }
        final cachedPosition = cachedClusterPositions[cachedClusterId];
        if (cachedPosition == null) continue;
        final metersPerPixelVal = _geometry.metersPerPixel(
          newCenter,
          zoom,
          tileSize,
        );
        final thresholdMeters = effectiveRadiusPx * metersPerPixelVal;
        final distance = Spherical.computeDistanceBetween(
          newCenter,
          cachedPosition,
        );
        if (distance <= thresholdMeters) {
          final combinedMembers = [...cachedMembers, ...merged.members];
          result.add(
            MergedCluster(center: cachedPosition, members: combinedMembers),
          );
          usedCachedClusters.add(cachedClusterId);
          mergedWithCached = true;
        }
      }

      if (!mergedWithCached) {
        result.add(merged);
      }
    }

    for (final MapEntry(key: cachedClusterId, value: cachedMembers)
        in cachedClusterGroups.entries) {
      if (usedCachedClusters.contains(cachedClusterId)) continue;
      final cachedPosition = cachedClusterPositions[cachedClusterId];
      if (cachedPosition == null) continue;
      result.add(MergedCluster(center: cachedPosition, members: cachedMembers));
    }

    for (final cachedMembers in cachedMarkerGroups.values) {
      if (cachedMembers.isEmpty) continue;
      result.add(
        MergedCluster(
          center: GeoPoint.from(cachedMembers.first.position),
          members: cachedMembers,
        ),
      );
    }

    return result;
  }

  /// まとまりごとに「クラスタにする／そのまま描く」を決め、中心と半径を
  /// 確定させる。
  ClusterPlan _buildPlan({
    required List<MergedCluster> finalMergedClusters,
    required double zoom,
    required double effectiveRadiusPx,
    required Map<String, PositionFingerPrint> currentFingerprints,
  }) {
    final entries = <PlannedEntry>[];
    final clusterMemberCenters = <String, GeoPoint>{};
    final clusterPositions = <String, GeoPoint>{};
    final assignments = <String, String>{};
    final coverageBounds = GeoRectBounds();

    for (final merged in finalMergedClusters) {
      if (merged.members.length < _minClusterSize) {
        for (final member in merged.members) {
          coverageBounds.extend(member.position);
          assignments[member.id] = member.id;
        }
        entries.add(PlannedEntrySingles(merged.members));
        continue;
      }

      // 凸包の靴ひも重心を中心にする。全員がほぼ同じ点にいて凸包が潰れる
      // 場合はメンバー平均へ落とす（同じ会場のクラスタが最初の 1 人の位置や
      // 前回のキャッシュ位置ではなく、その会場に出るようにするため）。
      final hull = _geometry.convexHullProjected(merged.members);
      final centroidProjected = _geometry.polygonCentroidProjected(hull);
      final centroid = centroidProjected == null
          ? null
          : _geometry.unproject(centroidProjected);

      // 中心は毎回の再クラスタで現在のメンバーから計算し直す。メンバーが
      // 変わらないパンでは同じ重心になるのでちらつかず、メンバーが変われば
      // 古いキャッシュ位置に貼り付かず本来の中心へ動く。
      final center = GeoPoint.from(
        centroid ?? _geometry.averagePosition(merged.members),
      );
      final cell = _builder.cellOf(center, zoom, effectiveRadiusPx);
      final clusterId = _builder.buildClusterId(cell, zoom);
      final radiusMeters = _geometry.calculateClusterRadiusMeters(
        center,
        merged.members,
      );

      for (final member in merged.members) {
        clusterMemberCenters[member.id] = center;
        assignments[member.id] = clusterId;
      }
      clusterPositions[clusterId] = center;
      _geometry.extendCoverageBounds(coverageBounds, center, radiusMeters);

      entries.add(
        PlannedEntryCluster(
          PlannedCluster(
            id: clusterId,
            center: center,
            members: merged.members,
            radiusMeters: radiusMeters,
            cell: cell,
            hullPoints: hull.length >= 3
                ? [for (final point in hull) _geometry.unproject(point)]
                : const [],
          ),
        ),
      );
    }

    return ClusterPlan(
      entries: entries,
      clusterMemberCenters: clusterMemberCenters,
      clusterPositions: clusterPositions,
      assignments: assignments,
      coverageBounds: coverageBounds,
      sourceFingerprints: currentFingerprints,
    );
  }

  static const CLUSTER_ID_PREFIX = 'cluster_';
}
