part of '../maplibre_shape_overlay_renderer.dart';

/// MapLibre 用のポリゴンコントローラ。差分計算・クリックはコアの PolygonController、
/// 塗りと輪郭の 2 系統の描画は [MapLibrePolygonCompositeRenderer] が担う。
class MapLibrePolygonController
    extends PolygonController<MapLibreActualPolygon> {
  MapLibrePolygonController({required this.renderer})
    : super(polygonManager: renderer.fill.polygonManager, renderer: renderer);

  @override
  int get zIndex => 2;

  @override
  final MapLibrePolygonCompositeRenderer renderer;

  @override
  void destroy() {
    super.destroy();
    // The outlines live in the outline renderer's manager, which core does not know about.
    renderer.outline.polylineManager.clear();
  }
}
