import 'dart:async';
import '../shapetile/gl_shape_rasterizer.dart';
import '../shapetile/shape_tile_renderer.dart';
import '../shapetile/shape_tile_set.dart';
import '../tileserver/local_tile_server.dart';
import '../tileserver/tile_server_registry.dart';
import 'polyline.dart';
import 'polyline_tile_geometry.dart';
import '../polygon/polygon_tile_geometry.dart' show canTilePath;

class PolylineTileSet {
  PolylineTileSet(
      {required LocalTileServer server,
      ShapeSceneRasterizer rasterize = GlShapeRasterizer.render})
      : shapes = ShapeTileSet(
          routePrefix: 'polylines',
          server: server,
          renderer: ShapeTileRenderer(
              painter: PolylineTilePainter(), rasterize: rasterize),
          zIndexOf: (state) => state.zIndex,
          toTile: (state) => canTile(state) ? TilePolyline.from(state) : null,
        );

  static Future<PolylineTileSet> create(
          {LocalTileServer? server,
          ShapeSceneRasterizer rasterize = GlShapeRasterizer.render}) async =>
      PolylineTileSet(
          server: server ?? await TileServerRegistry.get(),
          rasterize: rasterize);

  final ShapeTileSet<PolylineState, TilePolyline, PolylineTileShape> shapes;
  ShapeTileRenderer<TilePolyline, PolylineTileShape> get renderer =>
      shapes.renderer;
  String get routeId => shapes.routeId;
  int get tileSize => shapes.tileSize;
  FutureOr<void> Function(String)? get onTemplateChanged =>
      shapes.onTemplateChanged;
  set onTemplateChanged(FutureOr<void> Function(String)? value) =>
      shapes.onTemplateChanged = value;
  Future<String> setPolylines(List<PolylineState> states) =>
      shapes.setShapes(states);
  bool has(String id) => shapes.has(id);
  void update(PolylineState state) => shapes.update(state);
  void remove(String id) => shapes.remove(id);
  String template() => shapes.template();
  void dispose() => shapes.dispose();

  static bool canTile(PolylineState state) =>
      !state.geodesic && canTilePath(state.points, minimumPoints: 2);
  static int vertexCount(List<PolylineState> states) =>
      polylineVertexCountOf(states);
}
