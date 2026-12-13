part of '../maplibre_shape_overlay_renderer.dart';

class MapLibreCircleController extends CircleController<MapLibreActualCircle> {
  MapLibreCircleController({
    required this.renderer,
    CircleManagerInterface<MapLibreActualCircle>? circleManager,
  }) : super(
         circleManager: circleManager ?? renderer.circleManager,
         renderer: renderer,
       );

  @override
  final MapLibreCircleOverlayRenderer renderer;
}
