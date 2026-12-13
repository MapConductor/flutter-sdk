import 'dart:math' as math;
import '../internal_map_conductor_api.dart';
import 'dart:typed_data';

class NeedsBatches implements Exception {}

class Floats {
  Floats([int capacity = 1024]) : _data = Float32List(capacity);
  Float32List _data;
  Float32List get data => _data;
  int _size = 0;
  int get size => _size;
  void _reserve(int n) {
    if (_size + n > _data.length)
      _data = Float32List(math.max(16, _data.length * 2))..setAll(0, _data);
  }

  void add(double value) {
    _reserve(1);
    _data[_size++] = value;
  }

  void add2(double a, double b) {
    _reserve(2);
    _data[_size++] = a;
    _data[_size++] = b;
  }

  void clear() => _size = 0;
}

/// Half-open ranges in vertices, covers and circle instances respectively.
typedef Batch = ({
  (int, int) fill,
  (int, int) fillCovers,
  (int, int) circles,
  (int, int) stroke,
  (int, int) strokeCovers
});

class GlShapeScene {
  GlShapeScene(this.pixels, {this.orderedCircles = false});
  final int pixels;
  final bool orderedCircles;
  static const COVER_FLOATS = 8;
  static const CIRCLE_FLOATS = 13;
  final _commands = <ShapeDrawCommand>[];
  List<ShapeDrawCommand> get commands => List.unmodifiable(_commands);
  bool get isEmpty => _commands.isEmpty;

  // CPU rasterization reads commands directly. Only materialize the Android
  // vertex buffers when a consumer actually requests one.
  _Geometry? _geometry;
  _Geometry get _mesh => _geometry ??= _Geometry(_commands, _ends);
  Floats get fill => _mesh.fill;
  Floats get stroke => _mesh.stroke;
  Floats get fillCovers => _mesh.fillCovers;
  Floats get strokeCovers => _mesh.strokeCovers;
  Floats get circles => _mesh.circles;
  Floats get lineVertices => _mesh.lineVertices;
  IntList get lineColors => _mesh.lineColors;
  int get lineCount => _mesh.lineCount;
  final _ends = <int>[];
  List<Batch> get batches => List.unmodifiable(_mesh.batches);
  late final int _cells = (pixels + 7) ~/ 8;
  late final _occupied = Uint8List(_cells * _cells);
  late final _touched = IntList();
  void _append(ShapeDrawCommand command) {
    _commands.add(command);
    _geometry?.record(command);
  }

  bool _claim(double left, double top, double right, double bottom) {
    if (right < 0 || bottom < 0 || left > pixels || top > pixels) return false;
    final x0 = math.max(0, left.floor() ~/ 8),
        y0 = math.max(0, top.floor() ~/ 8);
    final x1 = math.min(_cells - 1, right.ceil() ~/ 8),
        y1 = math.min(_cells - 1, bottom.ceil() ~/ 8);
    if (x0 > x1 || y0 > y1) return false;
    overlap:
    for (int y = y0; y <= y1; y++) {
      for (int x = x0; x <= x1; x++) {
        if (_occupied[y * _cells + x] != 0) {
          _close();
          break overlap;
        }
      }
    }
    for (int y = y0; y <= y1; y++) {
      for (int x = x0; x <= x1; x++) {
        final i = y * _cells + x;
        _occupied[i] = 1;
        _touched.add(i);
      }
    }
    return true;
  }

  void _close() {
    if (_commands.isNotEmpty &&
        (_ends.isEmpty || _ends.last != _commands.length)) {
      _ends.add(_commands.length);
      _geometry?.close();
    }
    for (int i = 0; i < _touched.size; i++) {
      _occupied[_touched[i]] = 0;
    }
    _touched.clear();
  }

  GlShapeScene finish() {
    _close();
    return this;
  }

  void addCircle(double x, double y, double radius, double strokeWidth,
      int fill, int stroke,
      {int kind = 0}) {
    if (!orderedCircles) {
      final reach = radius + strokeWidth / 2 + 1;
      if (!(kind == 1
          ? _claim(x, y, x + radius, y + strokeWidth)
          : _claim(x - reach, y - reach, x + reach, y + reach))) return;
    }

    _append(ShapeCircleCommand(x, y, radius, strokeWidth, fill, stroke, kind));
  }

  void addPolygon(List<Float32List> rings,
      {required int fill, required int outline, required double strokeWidth}) {
    if (orderedCircles) throw NeedsBatches();
    if (rings.isEmpty || rings.first.length < 6 || fill == 0 && outline == 0)
      return;
    final first = rings.first;
    final box = _bounds(first);
    final pad = 1 + (outline != 0 ? strokeWidth / 2 : 0);
    if (!_claim(box[0] - pad, box[1] - pad, box[2] + pad, box[3] + pad)) return;
    _append(ShapePolygonCommand(rings, fill, outline, strokeWidth));
  }

  void addLine(Float32List points, int color, double strokeWidth) {
    if (points.length >= 4 && strokeWidth > 0)
      _append(ShapeLineCommand(points, color, strokeWidth));
  }

  void addLineDot(double x, double y, double radius, int color) =>
      _append(ShapeCircleCommand(x, y, radius, 0, color, 0, 0, lineDot: true));

  static int packColor(int argb) {
    final a = (argb >>> 24) & 255;
    int channel(int shift) => (((argb >>> shift) & 255) * a + 127) ~/ 255;
    return (channel(16) | (channel(8) << 8) | (channel(0) << 16) | (a << 24))
        .toSigned(32);
  }

  static void addColor(Floats to, int argb) {
    final a = ((argb >>> 24) & 255) / 255;
    to.add2(((argb >>> 16) & 255) / 255 * a, ((argb >>> 8) & 255) / 255 * a);
    to.add2((argb & 255) / 255 * a, a);
  }

  static Float32List _bounds(Float32List points) {
    final b =
        Float32List.fromList([points[0], points[1], points[0], points[1]]);
    for (var i = 2; i + 1 < points.length; i += 2) {
      b[0] = math.min(b[0], points[i]);
      b[1] = math.min(b[1], points[i + 1]);
      b[2] = math.max(b[2], points[i]);
      b[3] = math.max(b[3], points[i + 1]);
    }
    return b;
  }

  static final _units = List.generate(33, (n) {
    final unit = Float32List(n * 2);
    for (int i = 0; i < n; i++) {
      final a = i / n * 2 * math.pi;
      unit[2 * i] = math.cos(a);
      unit[2 * i + 1] = math.sin(a);
    }
    return unit;
  });
  static void disc(double cx, double cy, double radius, Floats out) {
    final unit = _units[((radius * 2).ceil() + 4).clamp(6, 32)];
    var px = cx + unit[unit.length - 2] * radius, py = cy + unit.last * radius;
    for (int i = 0; i < unit.length; i += 2) {
      final nx = cx + unit[i] * radius, ny = cy + unit[i + 1] * radius;
      out.add2(cx, cy);
      out.add2(px, py);
      out.add2(nx, ny);
      px = nx;
      py = ny;
    }
  }

  static void strokeGeometry(
      Float32List points, bool closed, double halfWidth, Floats out) {
    final n = points.length ~/ 2;
    if (n < 2 || halfWidth <= 0) return;
    for (int i = 0; i < (closed ? n : n - 1); i++) {
      final j = (i + 1) % n;
      final ax = points[2 * i],
          ay = points[2 * i + 1],
          bx = points[2 * j],
          by = points[2 * j + 1];
      final dx = bx - ax, dy = by - ay, length = math.sqrt(dx * dx + dy * dy);
      if (length <= 0) continue;
      final nx = -dy / length * halfWidth, ny = dx / length * halfWidth;
      out.add2(ax + nx, ay + ny);
      out.add2(ax - nx, ay - ny);
      out.add2(bx + nx, by + ny);
      out.add2(ax - nx, ay - ny);
      out.add2(bx - nx, by - ny);
      out.add2(bx + nx, by + ny);
    }
    for (int i = 0; i < n; i++) {
      disc(points[2 * i], points[2 * i + 1], halfWidth, out);
    }
  }
}

class _Geometry {
  final fill = Floats(),
      stroke = Floats(),
      fillCovers = Floats(256),
      strokeCovers = Floats(256),
      circles = Floats(),
      lineVertices = Floats(),
      _lineScratch = Floats();
  final lineColors = IntList();
  int lineCount = 0;
  final batches = <Batch>[];
  _Geometry(List<ShapeDrawCommand> commands, List<int> ends) {
    int next = 0;
    for (int i = 0; i < commands.length; i++) {
      record(commands[i]);
      if (next < ends.length && i + 1 == ends[next]) {
        close();
        next++;
      }
    }
  }

  void close() {
    final last = batches.lastOrNull;
    final batch = (
      fill: (last?.fill.$2 ?? 0, fill.size ~/ 2),
      fillCovers: (
        last?.fillCovers.$2 ?? 0,
        fillCovers.size ~/ GlShapeScene.COVER_FLOATS
      ),
      circles: (
        last?.circles.$2 ?? 0,
        circles.size ~/ GlShapeScene.CIRCLE_FLOATS
      ),
      stroke: (last?.stroke.$2 ?? 0, stroke.size ~/ 2),
      strokeCovers: (
        last?.strokeCovers.$2 ?? 0,
        strokeCovers.size ~/ GlShapeScene.COVER_FLOATS
      )
    );
    if (batch.fillCovers.$1 != batch.fillCovers.$2 ||
        batch.circles.$1 != batch.circles.$2 ||
        batch.strokeCovers.$1 != batch.strokeCovers.$2) batches.add(batch);
  }

  void record(ShapeDrawCommand command) {
    switch (command) {
      case ShapeCircleCommand c:
        if (c.lineDot) {
          _lineScratch.clear();
          GlShapeScene.disc(c.x, c.y, c.radius, _lineScratch);
          _endLine(c.fill);
          return;
        }
        circles.add2(c.x, c.y);
        circles.add2(c.radius, c.strokeWidth);
        GlShapeScene.addColor(circles, c.fill);
        GlShapeScene.addColor(circles, c.stroke);
        circles.add(c.kind.toDouble());
      case ShapePolygonCommand c:
        final first = c.rings.first;
        final b = GlShapeScene._bounds(first);
        void cover(Floats to, double pad, int color) {
          to.add2(b[0] - pad, b[1] - pad);
          to.add2(b[2] + pad, b[3] + pad);
          GlShapeScene.addColor(to, color);
        }
        if (c.fill != 0) {
          for (final ring in c.rings) {
            final n = ring.length ~/ 2;
            if (n < 3) continue;
            for (var i = 0; i < n; i++) {
              final j = (i + 1) % n;
              fill.add2(first[0], first[1]);
              fill.add2(ring[2 * i], ring[2 * i + 1]);
              fill.add2(ring[2 * j], ring[2 * j + 1]);
            }
          }
          cover(fillCovers, 1, c.fill);
        }
        if (c.outline != 0) {
          GlShapeScene.strokeGeometry(first, true, c.strokeWidth / 2, stroke);
          cover(strokeCovers, 1 + c.strokeWidth / 2, c.outline);
        }
      case ShapeLineCommand c:
        _lineScratch.clear();
        GlShapeScene.strokeGeometry(
            c.points, false, c.strokeWidth / 2, _lineScratch);
        _endLine(c.color);
    }
  }

  void _endLine(int color) {
    if (_lineScratch.size == 0) return;
    final depth = 1 - (++lineCount) / 4194304;
    final packed = GlShapeScene.packColor(color);
    for (var i = 0; i < _lineScratch.size; i += 2) {
      lineVertices.add2(_lineScratch.data[i], _lineScratch.data[i + 1]);
      lineVertices.add(depth);
      lineColors.add(packed);
    }
  }
}

sealed class ShapeDrawCommand {
  const ShapeDrawCommand();
}

final class ShapeCircleCommand extends ShapeDrawCommand {
  const ShapeCircleCommand(this.x, this.y, this.radius, this.strokeWidth,
      this.fill, this.stroke, this.kind,
      {this.lineDot = false});
  final bool lineDot;
  final double x;
  final double y;
  final double radius;
  final double strokeWidth;
  final int fill;
  final int stroke;

  /// 0 is a circle, 1 is a square pixel with a top-left origin.
  final int kind;
}

final class ShapePolygonCommand extends ShapeDrawCommand {
  const ShapePolygonCommand(
      this.rings, this.fill, this.outline, this.strokeWidth);
  final List<Float32List> rings;
  final int fill;
  final int outline;
  final double strokeWidth;
}

final class ShapeLineCommand extends ShapeDrawCommand {
  const ShapeLineCommand(this.points, this.color, this.strokeWidth);
  final Float32List points;
  final int color;
  final double strokeWidth;
}

Float32List toTilePixels(
    Float64List points, double originX, double originY, double ratio) {
  final out = Float32List(points.length);
  for (var i = 0; i < points.length; i += 2) {
    out[i] = (points[i] - originX) * ratio;
    out[i + 1] = (points[i + 1] - originY) * ratio;
  }
  return out;
}

/// Reusable integer buffer for the rasterizer's touched pixels.
@InternalMapConductorApi()
class IntList {
  IntList([int capacity = 256]) : _data = Int32List(capacity);
  Int32List _data;
  Int32List get data => _data;
  int _size = 0;
  int get size => _size;
  int operator [](int index) => _data[index];
  void add(int value) {
    if (size == _data.length)
      _data = Int32List(math.max(16, size * 2))..setAll(0, _data);
    _data[_size++] = value;
  }

  void clear() => _size = 0;
}
