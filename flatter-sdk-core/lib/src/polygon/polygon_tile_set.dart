import 'dart:async';
import '../shapetile/gl_shape_rasterizer.dart';
import 'polygon_tile_renderer.dart';
import '../shapetile/shape_tile_renderer.dart';
import '../shapetile/shape_tile_set.dart';
import '../tileserver/local_tile_server.dart';
import '../tileserver/tile_server_registry.dart';
import 'polygon.dart';
import 'polygon_tile_geometry.dart';

class PolygonTileSet {
  PolygonTileSet(
      {required LocalTileServer server,
      ShapeSceneRasterizer rasterize = GlShapeRasterizer.render})
      : shapes = ShapeTileSet(
          routePrefix: 'polygons',
          server: server,
          renderer: PolygonTileRenderer(rasterize: rasterize),
          zIndexOf: (state) => state.zIndex,
          toTile: (state) => canTile(state) ? TilePolygon.from(state) : null,
        );

  static Future<PolygonTileSet> create(
          {LocalTileServer? server,
          ShapeSceneRasterizer rasterize = GlShapeRasterizer.render}) async =>
      PolygonTileSet(
          server: server ?? await TileServerRegistry.get(),
          rasterize: rasterize);

  final ShapeTileSet<PolygonState, TilePolygon, TileShape> shapes;
  ShapeTileRenderer<TilePolygon, TileShape> get renderer => shapes.renderer;
  String get routeId => shapes.routeId;
  int get tileSize => shapes.tileSize;
  FutureOr<void> Function(String)? get onTemplateChanged =>
      shapes.onTemplateChanged;
  set onTemplateChanged(FutureOr<void> Function(String)? value) =>
      shapes.onTemplateChanged = value;
  Future<String> setPolygons(List<PolygonState> states) =>
      shapes.setShapes(states);
  bool has(String id) => shapes.has(id);
  void update(PolygonState state) => shapes.update(state);
  void remove(String id) => shapes.remove(id);
  String template() => shapes.template();
  void dispose() => shapes.dispose();

  static bool canTile(PolygonState state) =>
      !state.geodesic && canTilePath(state.points, minimumPoints: 3);
  static int vertexCount(List<PolygonState> states) => vertexCountOf(states);
}
