import 'dart:math' as math;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

import '../google_map_type_alias.dart';
import '../google_map_view_holder.dart';
import '../google_map_z_index.dart';

/// android-sdk の `GoogleMapCircleOverlayRenderer`。円は geodesic にも描けるよう
/// ネイティブの Polygon で描く。
class GoogleMapCircleOverlayRenderer
    extends AbstractCircleOverlayRenderer<GoogleMapActualCircle> {
  GoogleMapCircleOverlayRenderer({required this.holder});

  final GoogleMapViewHolder holder;

  GoogleMapObjectStore<gm.Polygon> get _store => holder.map.polygons;

  @override
  GoogleMapActualCircle? createCircle(CircleState state) {
    final circle = _build(state);
    _store.put(circle);
    return circle;
  }

  @override
  void removeCircle(CircleEntityInterface<GoogleMapActualCircle> entity) {
    final circle = entity.circle;
    if (circle != null) _store.remove(circle.polygonId);
  }

  @override
  GoogleMapActualCircle? updateCircleProperties(
    GoogleMapActualCircle? circle,
    CircleEntityInterface<GoogleMapActualCircle> current,
    CircleEntityInterface<GoogleMapActualCircle> prev,
  ) => createCircle(current.state);

  @override
  Future<void> onPostProcess() => _store.flush();

  gm.Polygon _build(CircleState state) => gm.Polygon(
    // Circles share the polygon namespace of the map with polygons.
    polygonId: gm.PolygonId('circle-${state.id}'),
    points: circlePoints(state, adjustedRadiusMeters(state)),
    strokeColor: state.strokeColor,
    // The plugin takes logical pixels and applies the density itself.
    strokeWidth: state.strokeWidth.round(),
    fillColor: state.fillColor,
    geodesic: state.geodesic,
    zIndex: googleZIndex(
      OverlayKind.Circle,
      state.zIndex ?? calculateZIndex(state.center),
    ),
  );

  /// コア共通の [circleToRing] で円リングを生成し、Google の LatLng（閉じたリング）へ変換する。
  List<gm.LatLng> circlePoints(CircleState state, double radiusMeters) => [
    for (final point in closeRing(
      circleToRing(
        center: state.center,
        radiusMeters: radiusMeters,
        geodesic: state.geodesic,
      ),
    ))
      point.toLatLng(),
  ];

  /// The radius grown by half the stroke, so that the stroke's inner edge
  /// sits on the radius as on the other providers. android-sdk measures the
  /// half stroke with the projection; Google's ground scale at the camera's
  /// zoom gives the same length without a platform round trip (256 dp world
  /// at zoom 0).
  double adjustedRadiusMeters(CircleState state) {
    final strokeWidthDp = state.strokeWidth;
    if (strokeWidthDp <= 0) return state.radiusMeters;
    final camera = holder.map.cameraPosition;
    final metersPerDp =
        Earth.CIRCUMFERENCE_METERS *
        math.cos(state.center.latitude * math.pi / 180) /
        (256 * math.pow(2, camera.zoom));
    return state.radiusMeters + metersPerDp * strokeWidthDp / 2;
  }
}
