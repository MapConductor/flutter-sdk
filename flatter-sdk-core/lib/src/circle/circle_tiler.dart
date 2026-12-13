import 'dart:async';
import 'dart:math' as math;
import '../projection/earth.dart';
import '../projection/web_mercator.dart';
import '../utils_domain.dart' show normalizeLng;

import '../raster/raster_layer.dart';
import '../raster/raster_layer_source.dart';
import '../shapetile/shape_tiler.dart';
import '../shapetile/tiled_shape_overlay_controller.dart';
import '../tileserver/local_tile_server.dart';
import '../shapetile/tile_activity.dart';
import 'circle.dart';
import 'circle_tile_geometry.dart';
import 'circle_tile_set.dart';
import 'circle_tiling_options.dart';

const CIRCLE_TILE_LAYER_ID = 'mc-circle-tiles';

RasterLayerState circleTileRasterLayerState(String template,
        {int tileSize = 256}) =>
    RasterLayerState(
        id: CIRCLE_TILE_LAYER_ID,
        source: RasterLayerSource.UrlTemplate(
            template: template, tileSize: tileSize));

class CircleTiler implements ShapeTilingSupport<CircleState> {
  CircleTiler(
      {required LocalTileServer server,
      this.options = CircleTilingOptions.Default})
      : tiles = CircleTileSet(server: server) {
    _tiler = ShapeTiler(
      tileSet: tiles.shapes,
      canTile: CircleTileSet.canTile,
      vertexCount: (_) => 0,
      shouldUseTiles: (count, vertices) => options.shouldUseTiles(count),
      onTemplate: (template, size) => onTemplate?.call(template, size),
    );
  }

  CircleTilingOptions options;
  FutureOr<void> Function(String? template, int tileSize)? onTemplate;
  final CircleTileSet tiles;
  late final ShapeTiler<CircleState, TileCircle, CircleTileShape> _tiler;

  CircleState? state(String id) => tiles.shapes.source(id);
  void visitStates(void Function(CircleState) action) =>
      tiles.shapes.visitSources(action);

  List<CircleState> states(
      double latitude, double longitude, double metersPerPixel) {
    if (!latitude.isFinite || !longitude.isFinite || !metersPerPixel.isFinite)
      return [];
    final lat =
        latitude.clamp(-WEB_MERCATOR_MAX_LATITUDE, WEB_MERCATOR_MAX_LATITUDE) *
            math.pi /
            180;
    final s = math.sin(lat);
    final x = (normalizeLng(longitude) + 180) / 360;
    final y = 0.5 - math.log((1 + s) / (1 - s)) / (4 * math.pi);
    final perMeter =
        1 / (Earth.CIRCUMFERENCE_METERS * math.max(math.cos(lat), 1e-6));
    // Android allows at least 64 px for transparent strokes and 100 m for rounding.
    final stroke = math.max(64.0, tiles.shapes.maxStroke);
    final pad = (metersPerPixel * stroke / 2 + 100) * perMeter;
    return tiles.shapes.sources(x - pad, y - pad, x + pad, y + pad);
  }

  TileActivity get activity => tiles.renderer.activity;
  @override
  Future<Set<String>> route(List<CircleState> data) => _tiler.route(data);
  @override
  List<CircleState> tiledStates() => _tiler.tiledStates();
  @override
  bool isTiled(String id) => _tiler.isTiled(id);
  @override
  void update(CircleState state) => _tiler.update(state);
  @override
  Future<void> reorder(CircleState state) => _tiler.reorder(state);
  @override
  void remove(String id) => _tiler.remove(id);
  @override
  void dispose() => _tiler.dispose();
  @override
  Future<void> clear() => _tiler.clear();
}
