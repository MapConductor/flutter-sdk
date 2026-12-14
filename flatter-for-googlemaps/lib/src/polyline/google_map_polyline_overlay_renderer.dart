import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

import '../adaptive_interpolation.dart';
import '../google_map_type_alias.dart';
import '../google_map_view_holder.dart';
import '../google_map_z_index.dart';

/// android-sdk の `GoogleMapPolylineOverlayRenderer`。
class GoogleMapPolylineOverlayRenderer
    extends AbstractPolylineOverlayRenderer<GoogleMapActualPolyline> {
  GoogleMapPolylineOverlayRenderer({required this.holder});

  final GoogleMapViewHolder holder;
  final _interpolationCache = LatLngInterpolationCache(maxEntries: 64);

  GoogleMapObjectStore<gm.Polyline> get _store => holder.map.polylines;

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

    final geoPoints = WGS84Geodesic.createInterpolatePoints(
      statePoints,
      maxSegmentLength: maxSegmentLength,
    );
    final points = [for (final point in geoPoints) point.toLatLng()];
    _interpolationCache.put(key, points);
    return points;
  }

  List<gm.LatLng> _points(PolylineState state) => state.geodesic
      ? _geodesicPoints(state.points)
      : [
          for (final point in Planar.createInterpolatePoints(state.points))
            point.toLatLng(),
        ];

  @override
  GoogleMapActualPolyline? createPolyline(PolylineState state) {
    final polyline = gm.Polyline(
      polylineId: gm.PolylineId(state.id),
      points: _points(state),
      color: state.strokeColor,
      // The plugin takes logical pixels and applies the density itself.
      width: state.strokeWidth.round(),
      geodesic: state.geodesic,
      zIndex: googleZIndex(OverlayKind.Polyline, state.zIndex),
    );
    _store.put(polyline);
    return polyline;
  }

  @override
  GoogleMapActualPolyline? updatePolylineProperties(
    GoogleMapActualPolyline? polyline,
    PolylineEntityInterface<GoogleMapActualPolyline> current,
    PolylineEntityInterface<GoogleMapActualPolyline> prev,
  ) => createPolyline(current.state);

  @override
  void removePolyline(PolylineEntityInterface<GoogleMapActualPolyline> entity) {
    final polyline = entity.polyline;
    if (polyline != null) _store.remove(polyline.polylineId);
  }

  @override
  Future<void> onPostProcess() => _store.flush();
}
