import 'dart:math' as math;
import '../shapetile/gl_shape_scene.dart' show GlShapeScene, toTilePixels;
import '../shapetile/shape_tile_renderer.dart' show ShapeTilePainter;
import 'dart:typed_data';

import '../polygon/polygon_tile_geometry.dart';
import 'polyline.dart';

class TilePolyline {
  const TilePolyline(
      {required this.path,
      required this.bbox,
      required this.color,
      required this.strokeWidth});

  final Float64List path;
  final Float64List bbox;
  final int color;
  final double strokeWidth;
  bool get visible => strokeWidth > 0 && isVisibleColor(color);

  static TilePolyline? from(PolylineState state) {
    if (state.points.length < 2) return null;
    final path = toMercatorRing(state.points);
    return TilePolyline(
        path: path,
        bbox: mercatorBounds(path),
        color: state.strokeColor.toARGB32(),
        strokeWidth: state.strokeWidth);
  }
}

sealed class PolylineTileShape {
  const PolylineTileShape();
}

final class PolylineTileDot extends PolylineTileShape {
  const PolylineTileDot(this.x, this.y);
  final double x;
  final double y;
}

final class PolylineTilePath extends PolylineTileShape {
  const PolylineTilePath(this.points);
  final Float64List points;
}

PolylineTileShape simplifyPolyline(TilePolyline line, double scale) {
  final bbox = line.bbox;
  final w = (bbox[2] - bbox[0]) * scale;
  final h = (bbox[3] - bbox[1]) * scale;
  if (w < 1 && h < 1) {
    return PolylineTileDot(
        (bbox[0] + bbox[2]) / 2 * scale, (bbox[1] + bbox[3]) / 2 * scale);
  }
  final snapped = snapTilePath(line.path, scale);
  if (snapped.length < 4) return PolylineTileDot(snapped[0], snapped[1]);
  return PolylineTilePath(
      douglasPeucker(snapped, snapped.length ~/ 2, DP_TOLERANCE_PX));
}

int polylineVertexCountOf(List<PolylineState> states) =>
    states.fold(0, (count, state) => count + state.points.length);

class PolylineTilePainter
    extends ShapeTilePainter<TilePolyline, PolylineTileShape> {
  @override
  List<double> bbox(TilePolyline item) => item.bbox;
  @override
  double strokeWidth(TilePolyline item) => item.visible ? item.strokeWidth : 0;
  @override
  bool isVisible(TilePolyline item) => item.visible;
  @override
  PolylineTileShape simplify(TilePolyline item, double scale) =>
      simplifyPolyline(item, scale);

  @override
  bool record(GlShapeScene scene, TilePolyline item, PolylineTileShape shape,
      double originX, double originY, double r) {
    if (!isVisible(item)) return false;
    switch (shape) {
      case PolylineTileDot(:final x, :final y):
        scene.addLineDot((x - originX) * r, (y - originY) * r,
            math.max(item.strokeWidth * r, 1) / 2, item.color);
      case PolylineTilePath(:final points):
        scene.addLine(toTilePixels(points, originX, originY, r), item.color,
            item.strokeWidth * r);
    }
    return true;
  }
}
