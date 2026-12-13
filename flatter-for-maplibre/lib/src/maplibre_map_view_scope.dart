import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'maplibre_view_controller.dart';

/// A complete snapshot of the overlays declared by MapLibreMapView.content.
class MapLibreMapViewScope {
  final _rasterLayers = <RasterLayerState>[];
  void rasterLayer(RasterLayerState state) => _rasterLayers.add(state);
  void rasterLayers(Iterable<RasterLayerState> states) =>
      _rasterLayers.addAll(states);
  final _groundImages = <GroundImageState>[];
  void groundImage(GroundImageState state) => _groundImages.add(state);
  void groundImages(Iterable<GroundImageState> states) =>
      _groundImages.addAll(states);
  final _polygons = <PolygonState>[];
  void polygon(PolygonState state) => _polygons.add(state);
  void polygons(Iterable<PolygonState> states) => _polygons.addAll(states);
  final _polylines = <PolylineState>[];
  void polyline(PolylineState state) => _polylines.add(state);
  void polylines(Iterable<PolylineState> states) => _polylines.addAll(states);
  final _circles = <CircleState>[];
  void circle(CircleState state) => _circles.add(state);
  void circles(Iterable<CircleState> states) => _circles.addAll(states);
  final _markers = <MarkerState>[];
  void marker(MarkerState state) => _markers.add(state);
  void markers(Iterable<MarkerState> states) => _markers.addAll(states);
  void rectangle(RectangleState state) => polygon(state.polygon);
  void rectangles(Iterable<RectangleState> states) =>
      polygons(states.map((state) => state.polygon));
  Future<void> apply(MapLibreViewController controller) async {
    await controller.compositionRasterLayers(_rasterLayers);
    await controller.compositionGroundImages(_groundImages);
    await controller.compositionPolygons(_polygons);
    await controller.compositionPolylines(_polylines);
    await controller.compositionCircles(_circles);
    await controller.compositionMarkers(_markers);
  }
}
