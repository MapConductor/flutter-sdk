import 'dart:async';

import '../raster/raster_layer.dart';
import '../raster/raster_layer_source.dart';
import '../shapetile/shape_tiler.dart';
import '../shapetile/tiled_shape_overlay_controller.dart';
import '../tileserver/local_tile_server.dart';
import '../shapetile/tile_activity.dart';
import 'polyline.dart';
import 'polyline_tile_geometry.dart';
import 'polyline_tile_set.dart';
import 'polyline_tiling_options.dart';

const POLYLINE_TILE_LAYER_ID = 'mc-polyline-tiles';

RasterLayerState polylineTileRasterLayerState(String template,
        {int tileSize = 256}) =>
    RasterLayerState(
        id: POLYLINE_TILE_LAYER_ID,
        source: RasterLayerSource.UrlTemplate(
            template: template, tileSize: tileSize));

class PolylineTiler implements ShapeTilingSupport<PolylineState> {
  PolylineTiler(
      {required LocalTileServer server,
      this.options = PolylineTilingOptions.Default})
      : tiles = PolylineTileSet(server: server) {
    _tiler = ShapeTiler(
      tileSet: tiles.shapes,
      canTile: PolylineTileSet.canTile,
      vertexCount: PolylineTileSet.vertexCount,
      shouldUseTiles: (count, vertices) =>
          options.shouldUseTiles(count, vertices),
      onTemplate: (template, size) => onTemplate?.call(template, size),
    );
  }

  PolylineTilingOptions options;
  FutureOr<void> Function(String? template, int tileSize)? onTemplate;
  final PolylineTileSet tiles;
  late final ShapeTiler<PolylineState, TilePolyline, PolylineTileShape> _tiler;

  TileActivity get activity => tiles.renderer.activity;
  @override
  Future<Set<String>> route(List<PolylineState> data) => _tiler.route(data);
  @override
  List<PolylineState> tiledStates() => _tiler.tiledStates();
  @override
  bool isTiled(String id) => _tiler.isTiled(id);
  @override
  void update(PolylineState state) => _tiler.update(state);
  @override
  Future<void> reorder(PolylineState state) => _tiler.reorder(state);
  @override
  void remove(String id) => _tiler.remove(id);
  @override
  void dispose() => _tiler.dispose();
  @override
  Future<void> clear() => _tiler.clear();
}
