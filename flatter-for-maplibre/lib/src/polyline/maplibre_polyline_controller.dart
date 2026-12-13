part of '../maplibre_shape_overlay_renderer.dart';

class MapLibrePolylineController
    extends PolylineController<MapLibreActualPolyline> {
  MapLibrePolylineController({
    required this.renderer,
    PolylineManagerInterface<MapLibreActualPolyline>? polylineManager,
  }) : super(
         polylineManager: polylineManager ?? renderer.polylineManager,
         renderer: renderer,
       );

  @override
  final MapLibrePolylineOverlayRenderer renderer;
}
