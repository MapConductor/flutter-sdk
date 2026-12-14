import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

import '../adaptive_interpolation.dart';
import '../google_map_type_alias.dart';
import '../google_map_view_holder.dart';
import '../google_map_z_index.dart';

/// android-sdk の `GoogleMapPolygonOverlayRenderer`。
///
/// Google Maps は穴（inner rings）をネイティブに描画できるため、ラスタタイルマスクは
/// 使わずネイティブの穴で描画する。
class GoogleMapPolygonOverlayRenderer
    extends AbstractPolygonOverlayRenderer<GoogleMapActualPolygon> {
  GoogleMapPolygonOverlayRenderer({required this.holder});

  final GoogleMapViewHolder holder;
  final _interpolationCache = LatLngInterpolationCache(maxEntries: 64);

  GoogleMapObjectStore<gm.Polygon> get _store => holder.map.polygons;

  List<gm.LatLng> _geodesicPoints(List<GeoPointInterface> statePoints) {
    final camera = holder.map.cameraPosition;
    final maxSegmentLength = AdaptiveInterpolation.maxSegmentLengthMeters(
      zoom: camera.zoom,
      latitude: camera.target.latitude,
    );
    final key = AdaptiveInterpolation.cacheKey(
      AdaptiveInterpolation.pointsHash(statePoints),
      maxSegmentLength,
    );
    final cached = _interpolationCache.get(key);
    if (cached != null) return cached;

    // リングの閉じる辺（末尾 → 先頭）も大圏で補間する。隣り合う点の間だけを補間すると、閉じる辺が
    // 直線の弦になり、塗りも輪郭（同じネイティブポリゴンの stroke）もそこだけ直線になる。
    final geoPoints = densifyPolygonRing(
      statePoints,
      geodesic: true,
      maxSegmentLength: maxSegmentLength,
    );
    final points = [for (final point in geoPoints) point.toLatLng()];
    _interpolationCache.put(key, points);
    return points;
  }

  List<gm.LatLng> _toLatLngRing(
    List<GeoPointInterface> statePoints,
    bool geodesic,
  ) => geodesic
      ? _geodesicPoints(statePoints)
      // geodesic=false も閉じる辺を緯度経度で線形補間する（輪郭のポリラインと同じ線。
      // 補間しないと閉じる辺だけメルカトルの直線になる）。
      : [
          for (final point in densifyPolygonRing(statePoints, geodesic: false))
            point.toLatLng(),
        ];

  List<List<gm.LatLng>> _toLatLngHoles(
    List<List<GeoPointInterface>> holes,
    bool geodesic,
  ) => [
    for (final ring in holes)
      if (_toLatLngRing(ring, geodesic) case final points
          when points.length >= 3)
        points,
  ];

  /// 複数の穴が重なっている場合は結合（union）して重複を解消する。
  /// 他プロバイダと同じ [PolygonUnion.unionHoles] を用いる。
  PolygonState _resolveHoles(PolygonState state) =>
      state.holes.length > 1 ? state.unionHoles() : state;

  @override
  GoogleMapActualPolygon? createPolygon(PolygonState state) {
    final resolved = _resolveHoles(state);
    final polygon = gm.Polygon(
      polygonId: gm.PolygonId(state.id),
      points: _toLatLngRing(resolved.points, resolved.geodesic),
      holes: _toLatLngHoles(resolved.holes, resolved.geodesic),
      strokeColor: resolved.strokeColor,
      // The plugin takes logical pixels and applies the density itself.
      strokeWidth: resolved.strokeWidth.round(),
      fillColor: resolved.fillColor,
      zIndex: googleZIndex(OverlayKind.Polygon, resolved.zIndex),
    );
    _store.put(polygon);
    return polygon;
  }

  @override
  void removePolygon(PolygonEntityInterface<GoogleMapActualPolygon> entity) {
    final polygon = entity.polygon;
    if (polygon != null) _store.remove(polygon.polygonId);
  }

  @override
  GoogleMapActualPolygon? updatePolygonProperties(
    GoogleMapActualPolygon? polygon,
    PolygonEntityInterface<GoogleMapActualPolygon> current,
    PolygonEntityInterface<GoogleMapActualPolygon> prev,
  ) => createPolygon(current.state);

  @override
  Future<void> onPostProcess() => _store.flush();
}
