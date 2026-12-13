import 'dart:async';
import '../shapetile/gl_shape_rasterizer.dart';
import '../shapetile/shape_tile_renderer.dart';
import '../shapetile/shape_tile_set.dart';
import '../tileserver/local_tile_server.dart';
import '../tileserver/tile_server_registry.dart';
import '../utils_domain.dart' show normalizeLng;
import '../shapetile/shape_tile_storage.dart';
import 'circle_tile_file_storage_stub.dart'
    if (dart.library.io) 'circle_tile_file_storage.dart';
import 'circle.dart';
import 'circle_tile_geometry.dart';

class CircleTileSet {
  CircleTileSet(
      {required LocalTileServer server,
      ShapeSceneRasterizer rasterize = GlShapeRasterizer.render})
      : shapes = ShapeTileSet(
          routePrefix: 'circles',
          server: server,
          renderer: ShapeTileRenderer(
              painter: CircleTilePainter(), rasterize: rasterize),
          zIndexOf: effectiveZIndex,
          toTile: TileCircle.from,
          canTile: canTile,
          canReuse: (state, tile) => tile.matches(state),
          snapshotOf: (state) => state.tileSnapshot,
          createStorage: (states) {
            if (states.length <= 2000 || !supportsCircleFiles) return null;
            final order = StorageOrder.sortedBy(states.length, (i) {
              final center = states[i].center;
              return StorageOrder.mortonCellKey(
                  center.latitude, normalizeLng(center.longitude));
            });
            return createCircleStorage(
                states.length, (i) => TileCircle.from(states[i]), order);
          },
        );

  static Future<CircleTileSet> create(
          {LocalTileServer? server,
          ShapeSceneRasterizer rasterize = GlShapeRasterizer.render}) async =>
      CircleTileSet(
          server: server ?? await TileServerRegistry.get(),
          rasterize: rasterize);

  final ShapeTileSet<CircleState, TileCircle, CircleTileShape> shapes;
  ShapeTileRenderer<TileCircle, CircleTileShape> get renderer =>
      shapes.renderer;
  String get routeId => shapes.routeId;
  int get tileSize => shapes.tileSize;
  FutureOr<void> Function(String)? get onTemplateChanged =>
      shapes.onTemplateChanged;
  set onTemplateChanged(FutureOr<void> Function(String)? value) =>
      shapes.onTemplateChanged = value;
  Future<String> setCircles(List<CircleState> states) =>
      shapes.setShapes(states);
  bool has(String id) => shapes.has(id);
  void update(CircleState state) => shapes.update(state);
  void remove(String id) => shapes.remove(id);
  String template() => shapes.template();
  void dispose() => shapes.dispose();

  static bool canTile(CircleState state) => canTileCircle(state);
}
