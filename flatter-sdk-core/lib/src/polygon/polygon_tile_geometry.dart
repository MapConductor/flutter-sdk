import 'dart:math' as math;
import 'dart:typed_data';

import '../features/geo_point.dart';
import '../projection/web_mercator.dart';
import '../internal_map_conductor_api.dart';
import '../shapetile/shape_grid_index.dart';
import 'polygon.dart';

const DP_TOLERANCE_PX = 0.5;
const MIN_OUTLINED_PX = 4.0;

bool isVisibleColor(int argb) => argb & 0xff000000 != 0;

double mercatorY(double latitude) {
  final lat =
      latitude.clamp(-WEB_MERCATOR_MAX_LATITUDE, WEB_MERCATOR_MAX_LATITUDE);
  final sin = math.sin(lat * math.pi / 180);
  return 0.5 - math.log((1 + sin) / (1 - sin)) / (4 * math.pi);
}

Float64List toMercatorRing(List<GeoPointInterface> points) {
  final out = Float64List(points.length * 2);
  for (var i = 0; i < points.length; i++) {
    out[i * 2] = (points[i].longitude + 180) / 360;
    out[i * 2 + 1] = mercatorY(points[i].latitude);
  }
  return out;
}

Float64List mercatorBounds(Float64List points) {
  var minX = double.infinity;
  var minY = double.infinity;
  var maxX = -double.infinity;
  var maxY = -double.infinity;
  for (var i = 0; i < points.length; i += 2) {
    minX = math.min(minX, points[i]);
    minY = math.min(minY, points[i + 1]);
    maxX = math.max(maxX, points[i]);
    maxY = math.max(maxY, points[i + 1]);
  }
  return Float64List.fromList([minX, minY, maxX, maxY]);
}

bool canTilePath(List<GeoPointInterface> points, {required int minimumPoints}) {
  if (points.length < minimumPoints) return false;
  var west = double.infinity;
  var east = -double.infinity;
  for (final point in points) {
    if (!point.latitude.isFinite || !point.longitude.isFinite) return false;
    west = math.min(west, point.longitude);
    east = math.max(east, point.longitude);
  }
  return east - west < 180;
}

double signedArea(Float64List ring) {
  var area = 0.0;
  var j = ring.length - 2;
  for (var i = 0; i < ring.length; i += 2) {
    area += ring[j] * ring[i + 1] - ring[i] * ring[j + 1];
    j = i;
  }
  return area / 2;
}

Float64List reversedRing(Float64List ring) {
  final out = Float64List(ring.length);
  for (var i = 0; i < ring.length; i += 2) {
    final j = ring.length - i - 2;
    out[i] = ring[j];
    out[i + 1] = ring[j + 1];
  }
  return out;
}

Float64List snapTilePath(Float64List path, double scale) {
  final out = Float64List(path.length);
  var count = 0;
  var px = double.nan;
  var py = double.nan;
  for (var i = 0; i < path.length; i += 2) {
    final x = (path[i] * scale + 0.5).floorToDouble();
    final y = (path[i + 1] * scale + 0.5).floorToDouble();
    if (x == px && y == py) continue;
    out[count++] = x;
    out[count++] = y;
    px = x;
    py = y;
  }
  return Float64List.sublistView(out, 0, count);
}

Float64List douglasPeucker(Float64List points, int n, double tolerance) {
  if (n < 3) return Float64List.sublistView(points, 0, n * 2);
  final keep = Uint8List(n);
  keep[0] = keep[n - 1] = 1;
  final stack = IntList()
    ..add(0)
    ..add(n - 1);
  while (stack.size > 0) {
    final b = stack.pop(), a = stack.pop();
    final ax = points[a * 2];
    final ay = points[a * 2 + 1];
    final dx = points[b * 2] - ax;
    final dy = points[b * 2 + 1] - ay;
    final length = math.sqrt(dx * dx + dy * dy);
    var best = tolerance;
    var bestIndex = -1;
    for (var i = a + 1; i < b; i++) {
      final px = points[i * 2] - ax;
      final py = points[i * 2 + 1] - ay;
      final distance = length == 0
          ? math.sqrt(px * px + py * py)
          : (dy * px - dx * py).abs() / length;
      if (distance > best) {
        best = distance;
        bestIndex = i;
      }
    }
    if (bestIndex >= 0) {
      keep[bestIndex] = 1;
      stack
        ..add(a)
        ..add(bestIndex)
        ..add(bestIndex)
        ..add(b);
    }
  }
  final kept = <double>[];
  for (var i = 0; i < n; i++) {
    if (keep[i] != 0) {
      kept.add(points[i * 2]);
      kept.add(points[i * 2 + 1]);
    }
  }
  return Float64List.fromList(kept);
}

Float64List? simplifyRing(Float64List ring, double scale) {
  final snapped = snapTilePath(ring, scale);
  final simplified =
      douglasPeucker(snapped, snapped.length ~/ 2, DP_TOLERANCE_PX);
  return simplified.length >= 6 ? simplified : null;
}

class TilePolygon {
  const TilePolygon({
    required this.rings,
    required this.bbox,
    required this.fill,
    required this.stroke,
    required this.strokeWidth,
  });

  final List<Float64List> rings;
  final Float64List bbox;
  bool sameBox(TilePolygon other) {
    if (bbox.length != other.bbox.length) return false;
    for (int i = 0; i < bbox.length; i++) {
      final a = bbox[i], b = other.bbox[i];
      if (a.isNaN && b.isNaN) continue;
      if (a != b || a.isNegative != b.isNegative) return false;
    }
    return true;
  }

  final int fill;
  final int stroke;
  final double strokeWidth;

  bool get fillVisible => isVisibleColor(fill);
  bool get strokeVisible => strokeWidth > 0 && isVisibleColor(stroke);

  static TilePolygon? from(PolygonState state) {
    if (state.points.length < 3) return null;
    final rings = <Float64List>[];
    for (final points in [state.points, ...state.holes]) {
      if (points.length < 3) continue;
      var ring = toMercatorRing(points);
      final area = signedArea(ring);
      if (rings.isEmpty ? area < 0 : area > 0) ring = reversedRing(ring);
      rings.add(ring);
    }
    return TilePolygon(
        rings: rings,
        bbox: mercatorBounds(rings.first),
        fill: state.fillColor.toARGB32(),
        stroke: state.strokeColor.toARGB32(),
        strokeWidth: state.strokeWidth);
  }
}

sealed class TileShape {
  const TileShape();
}

final class PolygonTileRings extends TileShape {
  const PolygonTileRings(this.rings, {required this.outlined});
  final List<Float64List> rings;
  final bool outlined;
}

final class PolygonTileDot extends TileShape {
  const PolygonTileDot(this.x, this.y);
  final double x;
  final double y;
}

TileShape simplifyPolygon(TilePolygon polygon, double scale) {
  final bbox = polygon.bbox;
  final w = (bbox[2] - bbox[0]) * scale;
  final h = (bbox[3] - bbox[1]) * scale;
  final cx = (bbox[0] + bbox[2]) / 2 * scale;
  final cy = (bbox[1] + bbox[3]) / 2 * scale;
  if (w < 1 && h < 1)
    return PolygonTileDot(cx.floorToDouble(), cy.floorToDouble());
  final outer = simplifyRing(polygon.rings.first, scale);
  if (outer == null)
    return PolygonTileDot(
        (cx + 0.5).floorToDouble(), (cy + 0.5).floorToDouble());
  final rings = [outer];
  for (final ring in polygon.rings.skip(1)) {
    final simplified = simplifyRing(ring, scale);
    if (simplified != null) rings.add(simplified);
  }
  return PolygonTileRings(rings, outlined: math.max(w, h) >= MIN_OUTLINED_PX);
}

int vertexCountOf(List<PolygonState> states) => states.fold(
    0,
    (count, state) =>
        count +
        state.points.length +
        state.holes.fold(0, (sum, hole) => sum + hole.length));

/// Polygon-specific entry point to the shared tile index. The input array
/// defines draw order, including slots that have since been removed.
@InternalMapConductorApi()
class PolygonGridIndex {
  PolygonGridIndex(Map<int, Int32List> cells, Int32List large)
      : _grid = ShapeGridIndex(cells, large);
  PolygonGridIndex._(this._grid);
  final ShapeGridIndex _grid;
  static PolygonGridIndex build(List<TilePolygon?> polygons) =>
      PolygonGridIndex._(
          ShapeGridIndex.build(polygons.length, (i) => polygons[i]?.bbox));
  Int32List query(List<TilePolygon?> polygons, double minX, double minY,
          double maxX, double maxY) =>
      _grid.query((i) => polygons[i]?.bbox, minX, minY, maxX, maxY);
}

@InternalMapConductorApi()
class IntList {
  IntList([int capacity = 8]) : _data = Int32List(capacity);
  Int32List _data;
  int _size = 0;
  int get size => _size;
  void add(int v) {
    if (size == _data.length)
      _data = Int32List(math.max(8, size * 2))..setAll(0, _data);
    _data[_size++] = v;
  }

  int pop() {
    if (_size == 0) throw StateError('Empty stack');
    return _data[--_size];
  }

  Int32List toArray() => _data.sublist(0, size);
  Int32List toSortedDistinctArray() {
    final result = toArray()..sort();
    if (result.isEmpty) return result;
    int count = 1;
    for (int i = 1; i < size; i++) {
      if (result[i] != result[count - 1]) result[count++] = result[i];
    }
    return count == size ? result : result.sublist(0, count);
  }
}
