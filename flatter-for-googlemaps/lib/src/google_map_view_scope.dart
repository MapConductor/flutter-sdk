import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import 'google_map_view_controller.dart';

/// android-sdk の `GoogleMapViewScope`。GoogleMapView.content が宣言する
/// オーバーレイ一式のスナップショット。
///
/// 他の地図SDKにはない機能（StreetViewなど）は、ここで定義する。
class GoogleMapViewScope implements MapViewScope {
  final _rasterLayers = <RasterLayerState>[];
  @override
  void rasterLayer(RasterLayerState state) => _rasterLayers.add(state);
  @override
  void rasterLayers(Iterable<RasterLayerState> states) =>
      _rasterLayers.addAll(states);
  final _groundImages = <GroundImageState>[];
  @override
  void groundImage(GroundImageState state) => _groundImages.add(state);
  @override
  void groundImages(Iterable<GroundImageState> states) =>
      _groundImages.addAll(states);
  final _polygons = <PolygonState>[];
  @override
  void polygon(PolygonState state) => _polygons.add(state);
  @override
  void polygons(Iterable<PolygonState> states) => _polygons.addAll(states);
  final _polylines = <PolylineState>[];
  @override
  void polyline(PolylineState state) => _polylines.add(state);
  @override
  void polylines(Iterable<PolylineState> states) => _polylines.addAll(states);
  final _circles = <CircleState>[];
  @override
  void circle(CircleState state) => _circles.add(state);
  @override
  void circles(Iterable<CircleState> states) => _circles.addAll(states);
  final _markers = <MarkerState>[];
  @override
  void marker(MarkerState state) => _markers.add(state);
  @override
  void markers(Iterable<MarkerState> states) => _markers.addAll(states);
  @override
  void rectangle(RectangleState state) => polygon(state.polygon);
  @override
  void rectangles(Iterable<RectangleState> states) =>
      polygons(states.map((state) => state.polygon));
  final _contributions = <MapContentContribution>[];
  @override
  void contribute(MapContentContribution contribution) =>
      _contributions.add(contribution);

  /// Applies the snapshot. [host] keeps the contributions' effects across
  /// runs; it receives this run's contributions first, so that what the
  /// effects show is part of the snapshot.
  Future<void> apply(
    GoogleMapViewController controller, {
    MapContentHost? host,
  }) async {
    if (host != null) {
      await host.reconcile(_contributions);
      host.emit(this);
    }
    await controller.compositionRasterLayers(_rasterLayers);
    await controller.compositionGroundImages(_groundImages);
    await controller.compositionPolygons(_polygons);
    await controller.compositionPolylines(_polylines);
    await controller.compositionCircles(_circles);
    await controller.compositionMarkers(_markers);
  }
}
