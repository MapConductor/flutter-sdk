import '../shapetile/gl_shape_scene.dart' show GlShapeScene, toTilePixels;
import '../shapetile/gl_shape_rasterizer.dart';
import '../shapetile/shape_tile_renderer.dart';
import 'polygon_tile_geometry.dart';

class PolygonTileRenderer extends ShapeTileRenderer<TilePolygon, TileShape> {
  PolygonTileRenderer(
      {super.tileSize,
      super.cacheSizeBytes,
      super.rasterize = GlShapeRasterizer.render})
      : super(painter: PolygonTilePainter());
  void setPolygons(List<TilePolygon?> polygons) => replace(polygons);
}

class PolygonTilePainter extends ShapeTilePainter<TilePolygon, TileShape> {
  @override
  List<double> bbox(TilePolygon item) => item.bbox;
  @override
  double strokeWidth(TilePolygon item) =>
      item.strokeVisible ? item.strokeWidth : 0;
  @override
  bool isVisible(TilePolygon item) => item.fillVisible || item.strokeVisible;
  @override
  TileShape simplify(TilePolygon item, double scale) =>
      simplifyPolygon(item, scale);

  @override
  bool record(GlShapeScene scene, TilePolygon item, TileShape shape,
      double originX, double originY, double r) {
    if (!isVisible(item)) return false;
    switch (shape) {
      case PolygonTileDot(:final x, :final y):
        scene.addCircle((x - originX) * r, (y - originY) * r, r, r,
            item.fillVisible ? item.fill : item.stroke, 0,
            kind: 1);
      case PolygonTileRings(:final rings, :final outlined):
        final fill = item.fillVisible ? item.fill : 0;
        final outline = outlined && item.strokeVisible ? item.stroke : 0;
        if (fill == 0 && outline == 0) return false;
        scene.addPolygon(
            [for (final ring in rings) toTilePixels(ring, originX, originY, r)],
            fill: fill, outline: outline, strokeWidth: item.strokeWidth * r);
    }
    return true;
  }
}
