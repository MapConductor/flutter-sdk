import 'dart:math' as math;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';

/// クラスタリングが使う投影・境界・平均・凸包の計算。
///
/// ここにあるのは**すべて副作用のない計算**で、状態を持たない
/// （[geocell] は投影関数を借りるためだけに受け取る）。
/// [MarkerClusterStrategy] / [ClusterPlanner] / [ClusterMarkerAnimator] から
/// 共有され、単体で差し替え・検証ができる。
///
/// android-sdk の `ClusterGeometry.kt` と同じ関数を同じ名前で持つ。
class ClusterGeometry {
  ClusterGeometry(this._geocell);

  final HexGeocellInterface _geocell;

  /// Web メルカトルのピクセル座標へ投影する。
  (double, double) projectToPixel(
    GeoPointInterface position,
    double zoom,
    double tileSize,
  ) {
    final scale = tileSize * math.pow(2.0, zoom);
    final sinLat = math
        .sin(position.latitude * _DEG_TO_RAD)
        .clamp(-_MAX_SIN_LAT, _MAX_SIN_LAT)
        .toDouble();
    final x = (position.longitude + 180.0) / 360.0 * scale;
    final y =
        (0.5 - math.log((1.0 + sinLat) / (1.0 - sinLat)) / (4.0 * math.pi)) *
        scale;
    return (x, y);
  }

  double metersPerPixel(
    GeoPointInterface position,
    double zoom,
    double tileSize,
  ) {
    final scale = tileSize * math.pow(2.0, zoom);
    final latitudeRadians = position.latitude * _DEG_TO_RAD;
    return (Earth.CIRCUMFERENCE_METERS * math.cos(latitudeRadians)) / scale;
  }

  double wrapLongitude(double lon) => ((lon + 540.0) % 360.0) - 180.0;

  bool containsBounds(GeoRectBounds container, GeoRectBounds target) {
    if (container.isEmpty || target.isEmpty) return false;
    final sw = target.southWest;
    final ne = target.northEast;
    if (sw == null || ne == null) return false;
    return container.contains(sw) && container.contains(ne);
  }

  /// 日付変更線をまたぐ表現に対応した内外判定。
  ///
  /// [GeoRectBounds] は経度方向の最小の弧を選ぶ。日付変更線近くの小さな
  /// ビューポートではそれが正しいが、大きく引いた（地球儀のような）表示では
  /// 実際の可視範囲が 180 度を超え、最小の弧が補集合になってしまう。
  /// そのため低ズームでは「またいでいる境界＝広い範囲」とみなして補集合側を採る。
  bool containsInViewport(
    GeoRectBounds? bounds,
    GeoPointInterface point,
    double zoom,
  ) {
    if (bounds == null || bounds.isEmpty) return false;
    final sw = bounds.southWest;
    final ne = bounds.northEast;
    if (sw == null || ne == null) return false;

    final wrappedPoint = GeoPoint.from(point).wrap();
    final wrappedSw = sw.wrap();
    final wrappedNe = ne.wrap();

    if (wrappedPoint.latitude < wrappedSw.latitude ||
        wrappedPoint.latitude > wrappedNe.latitude) {
      return false;
    }

    final west = wrappedSw.longitude;
    final east = wrappedNe.longitude;

    // Normal case (no antimeridian crossing).
    if (west <= east) {
      return wrappedPoint.longitude >= west && wrappedPoint.longitude <= east;
    }

    final lowZoom = zoom <= _LOW_ZOOM_THRESHOLD;
    if (lowZoom) {
      return wrappedPoint.longitude >= east && wrappedPoint.longitude <= west;
    }
    return wrappedPoint.longitude >= west || wrappedPoint.longitude <= east;
  }

  void extendCoverageBounds(
    GeoRectBounds bounds,
    GeoPoint center,
    double radiusMeters,
  ) {
    final latPad = radiusMeters / Earth.RADIUS_METERS * (180.0 / math.pi);
    final latRad = center.latitude * _DEG_TO_RAD;
    final cosLat = math.max(math.cos(latRad), 1e-6);
    final lonPad =
        (radiusMeters / (Earth.RADIUS_METERS * cosLat)) * (180.0 / math.pi);
    bounds.extend(
      GeoPoint(
        latitude: center.latitude - latPad,
        longitude: center.longitude - lonPad,
      ),
    );
    bounds.extend(
      GeoPoint(
        latitude: center.latitude + latPad,
        longitude: center.longitude + lonPad,
      ),
    );
  }

  /// 実際の visibleRegion が取れないときのビューポート推定。
  ///
  /// 直前のビューポートの広さを 2^(zoomDelta) で伸縮し、現在のカメラ位置を
  /// 中心に置き直す。
  GeoRectBounds? estimateViewport({
    required double zoom,
    required GeoPointInterface center,
    required GeoRectBounds? lastKnownViewport,
    required double? lastKnownViewportZoom,
  }) {
    final base = lastKnownViewport;
    if (base == null) return null;
    final baseZoom = lastKnownViewportZoom;
    if (baseZoom == null) return null;
    final sw = base.southWest;
    final ne = base.northEast;
    if (sw == null || ne == null) return base;
    final zoomDelta = baseZoom - zoom;
    final scale = math.pow(2.0, zoomDelta).toDouble();
    final centerPoint = GeoPoint.from(center).wrap();
    final halfLat = (ne.latitude - sw.latitude).abs() / 2.0 * scale;
    final lonSpan = sw.longitude <= ne.longitude
        ? ne.longitude - sw.longitude
        : ne.longitude + 360.0 - sw.longitude;
    final halfLon = lonSpan.clamp(0.0, 360.0) / 2.0 * scale;
    final result = GeoRectBounds();
    result.extend(
      GeoPoint(
        latitude: (centerPoint.latitude - halfLat)
            .clamp(-90.0, 90.0)
            .toDouble(),
        longitude: wrapLongitude(centerPoint.longitude - halfLon),
      ),
    );
    result.extend(
      GeoPoint(
        latitude: (centerPoint.latitude + halfLat)
            .clamp(-90.0, 90.0)
            .toDouble(),
        longitude: wrapLongitude(centerPoint.longitude + halfLon),
      ),
    );
    return result;
  }

  bool hasCameraMoved(MapCameraPosition previous, MapCameraPosition current) {
    final distance = Spherical.computeDistanceBetween(
      previous.position,
      current.position,
    );
    if (distance > _PAN_ANIMATION_MIN_DISTANCE_METERS) return true;
    if ((previous.bearing - current.bearing).abs() > _CAMERA_ANGLE_EPSILON) {
      return true;
    }
    return (previous.tilt - current.tilt).abs() > _CAMERA_ANGLE_EPSILON;
  }

  GeoPoint interpolatePosition(
    GeoPointInterface start,
    GeoPointInterface end,
    double t,
  ) {
    final startAlt = start.altitude ?? 0.0;
    final endAlt = end.altitude ?? 0.0;
    return GeoPoint(
      latitude: start.latitude + (end.latitude - start.latitude) * t,
      longitude: start.longitude + (end.longitude - start.longitude) * t,
      altitude: startAlt + (endAlt - startAlt) * t,
    );
  }

  GeoPoint averagePosition(List<MarkerState> states) {
    var sumLat = 0.0;
    var sumLon = 0.0;
    for (final state in states) {
      sumLat += state.position.latitude;
      sumLon += state.position.longitude;
    }
    final count = math.max(states.length, 1);
    return GeoPoint.fromLatLong(sumLat / count, sumLon / count);
  }

  GeoPoint averageGeoPoints(List<GeoPoint> points) {
    if (points.isEmpty) return const GeoPoint.fromLatLong(0.0, 0.0);
    var sumLat = 0.0;
    var sumLon = 0.0;
    for (final point in points) {
      sumLat += point.latitude;
      sumLon += point.longitude;
    }
    final count = points.length;
    return GeoPoint.fromLatLong(sumLat / count, sumLon / count);
  }

  double calculateClusterRadiusMeters(
    GeoPoint center,
    List<MarkerState> members,
  ) {
    var maxDistance = 0.0;
    for (final state in members) {
      final distance = Spherical.computeDistanceBetween(center, state.position);
      if (distance > maxDistance) {
        maxDistance = distance;
      }
    }
    return maxDistance;
  }

  /// 投影座標の凸包（Andrew's monotone chain）。3 点未満に潰れる場合は空を返す。
  List<HullPoint> convexHullProjected(List<MarkerState> members) {
    if (members.length < 3) return const [];

    final seen = <(int, int)>{};
    final points = <HullPoint>[];
    for (final state in members) {
      final projected = _geocell.projection.project(state.position);
      final p = HullPoint(projected.x, projected.y);
      // Avoid degenerate duplicates due to float precision.
      if (seen.add(((p.x * 1e3).truncate(), (p.y * 1e3).truncate()))) {
        points.add(p);
      }
    }
    points.sort((a, b) {
      final byX = a.x.compareTo(b.x);
      return byX != 0 ? byX : a.y.compareTo(b.y);
    });

    if (points.length < 3) return const [];

    double cross(HullPoint o, HullPoint a, HullPoint b) =>
        (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x);

    final lower = <HullPoint>[];
    for (final p in points) {
      while (lower.length >= 2 &&
          cross(lower[lower.length - 2], lower[lower.length - 1], p) <= 0.0) {
        lower.removeLast();
      }
      lower.add(p);
    }

    final upper = <HullPoint>[];
    for (final p in points.reversed) {
      while (upper.length >= 2 &&
          cross(upper[upper.length - 2], upper[upper.length - 1], p) <= 0.0) {
        upper.removeLast();
      }
      upper.add(p);
    }

    // Remove the last point of each list (it's the starting point of the
    // other list).
    final hull = [
      ...lower.take(lower.length - 1),
      ...upper.take(upper.length - 1),
    ];
    return hull.length >= 3 ? hull : const [];
  }

  /// 靴ひも公式による多角形重心。面積が潰れている場合は頂点平均へ落とす。
  /// 外積は最初の頂点からの相対座標で取る。絶対座標のままだと値が大きすぎて、
  /// 数 m 間隔のマーカーでは桁落ちで重心が数十 km ずれる。
  HullPoint? polygonCentroidProjected(List<HullPoint> hull) {
    if (hull.length < 3) return null;

    final ox = hull[0].x;
    final oy = hull[0].y;
    var twiceArea = 0.0;
    var cx = 0.0;
    var cy = 0.0;
    for (var i = 0; i < hull.length; i++) {
      final a = hull[i];
      final b = hull[(i + 1) % hull.length];
      final ax = a.x - ox;
      final ay = a.y - oy;
      final bx = b.x - ox;
      final by = b.y - oy;
      final cross = ax * by - bx * ay;
      twiceArea += cross;
      cx += (ax + bx) * cross;
      cy += (ay + by) * cross;
    }

    if (twiceArea.abs() < 1e-6) {
      // Degenerate polygon: fallback to average.
      final ax = hull.fold(0.0, (sum, p) => sum + p.x) / hull.length;
      final ay = hull.fold(0.0, (sum, p) => sum + p.y) / hull.length;
      return HullPoint(ax, ay);
    }

    return HullPoint(ox + cx / (3.0 * twiceArea), oy + cy / (3.0 * twiceArea));
  }

  /// 投影座標を地理座標へ戻す。凸包・重心の結果を地図上へ載せるときに使う。
  GeoPoint unproject(HullPoint point) => GeoPoint.from(
    _geocell.projection.unproject(ProjectedPoint(point.x, point.y)).wrap(),
  );

  static const _DEG_TO_RAD = math.pi / 180.0;
  static const _MAX_SIN_LAT = 0.9999;
  static const _LOW_ZOOM_THRESHOLD = 4.0;
  static const _PAN_ANIMATION_MIN_DISTANCE_METERS = 1.0;
  static const _CAMERA_ANGLE_EPSILON = 1e-2;
}

/// android-sdk の `ClusterGeometry.HullPoint`（入れ子の data class）。
class HullPoint {
  const HullPoint(this.x, this.y);

  final double x;
  final double y;

  @override
  bool operator ==(Object other) =>
      other is HullPoint && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);
}
