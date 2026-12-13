import 'dart:async';

import '../raster/raster_layer.dart';
import '../raster/raster_layer_source.dart';
import '../shapetile/shape_tiler.dart';
import '../shapetile/tiled_shape_overlay_controller.dart';
import '../tileserver/local_tile_server.dart';
import '../shapetile/tile_activity.dart';
import 'polygon.dart';
import 'polygon_tile_geometry.dart';
import 'polygon_tile_set.dart';
import 'polygon_tiling_options.dart';

const POLYGON_TILE_LAYER_ID = 'mc-polygon-tiles';

RasterLayerState polygonTileRasterLayerState(String template,
        {int tileSize = 256}) =>
    RasterLayerState(
        id: POLYGON_TILE_LAYER_ID,
        source: RasterLayerSource.UrlTemplate(
            template: template, tileSize: tileSize));

class PolygonTiler implements ShapeTilingSupport<PolygonState> {
  PolygonTiler(
      {required LocalTileServer server,
      this.options = PolygonTilingOptions.Default})
      : tiles = PolygonTileSet(server: server) {
    _tiler = ShapeTiler(
      tileSet: tiles.shapes,
      canTile: PolygonTileSet.canTile,
      vertexCount: PolygonTileSet.vertexCount,
      shouldUseTiles: (count, vertices) =>
          options.shouldUseTiles(count, vertices),
      onTemplate: (template, size) => onTemplate?.call(template, size),
    );
  }

  PolygonTilingOptions options;
  FutureOr<void> Function(String? template, int tileSize)? onTemplate;
  final PolygonTileSet tiles;
  late final ShapeTiler<PolygonState, TilePolygon, TileShape> _tiler;

  TileActivity get activity => tiles.renderer.activity;
  @override
  Future<Set<String>> route(List<PolygonState> data) => _tiler.route(data);
  @override
  List<PolygonState> tiledStates() => _tiler.tiledStates();
  @override
  bool isTiled(String id) => _tiler.isTiled(id);
  @override
  void update(PolygonState state) => _tiler.update(state);
  @override
  Future<void> reorder(PolygonState state) => _tiler.reorder(state);
  @override
  void remove(String id) => _tiler.remove(id);
  @override
  void dispose() => _tiler.dispose();
  @override
  Future<void> clear() => _tiler.clear();
}
