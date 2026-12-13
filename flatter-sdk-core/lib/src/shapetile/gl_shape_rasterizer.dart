import 'dart:math' as math;
import 'dart:typed_data';

import '../polygon/polygon_tile_geometry.dart' show isVisibleColor;
import '../tileserver/tile_png_encoder.dart';
import 'gl_shape_scene.dart';
import 'shape_tile_renderer.dart';

/// Platform-independent fallback for providers without a GPU scene rasterizer.
abstract final class GlShapeRasterizer {
  static Uint8List render(GlShapeScene scene, bool Function() isCancelled) =>
      encodeTilePng(scene.pixels, scene.pixels, renderRgba(scene, isCancelled));

  static Uint8List renderRgba(GlShapeScene scene, bool Function() isCancelled) {
    final renderer = _Rasterizer(scene.pixels, isCancelled);
    for (final command in scene.commands) {
      renderer.checkCancellation();
      switch (command) {
        case ShapeCircleCommand():
          renderer.circle(command);
        case ShapePolygonCommand():
          renderer.polygon(command);
        case ShapeLineCommand():
          renderer.stroke(command.points, command.color, command.strokeWidth);
      }
    }
    return renderer.rgba;
  }
}

class _Rasterizer {
  final _visited = IntList();
  _Rasterizer(this.size, this.isCancelled)
      : rgba = Uint8List(size * size * 4),
        _strokeMask = Uint8List(size * size);

  final int size;
  final bool Function() isCancelled;
  final Uint8List rgba;
  final Uint8List _strokeMask;
  static const _samples = [0.25, 0.75];
  static const _bits = [0, 1, 1, 2, 1, 2, 2, 3, 1, 2, 2, 3, 2, 3, 3, 4];

  void checkCancellation() {
    if (isCancelled()) throw const ShapeTileRenderCancelled();
  }

  void _blend(int pixel, int color, int count) {
    if (count == 0) return;
    final src = ((color >>> 24) & 255) * count / 4;
    if (src == 0) return;
    final i = pixel * 4;
    final rest = rgba[i + 3] * (1 - src / 255);
    final alpha = src + rest;
    for (var channel = 0; channel < 3; channel++) {
      final value = (color >>> (16 - 8 * channel)) & 255;
      rgba[i + channel] =
          ((value * src + rgba[i + channel] * rest) / alpha).round();
    }
    rgba[i + 3] = alpha.round();
  }

  void circle(ShapeCircleCommand command) {
    final square = command.kind == 1;
    final x = command.x;
    final y = command.y;
    final radius = command.radius;
    final stroke =
        isVisibleColor(command.stroke) ? command.strokeWidth / 2 : 0.0;
    final inner = math.max(0, radius - stroke);
    final outer = radius + stroke;
    final x0 = (square ? x : x - outer).floor().clamp(0, size);
    final y0 = (square ? y : y - outer).floor().clamp(0, size);
    final x1 = (x + outer).ceil().clamp(0, size);
    final y1 = (y + outer).ceil().clamp(0, size);
    for (var py = y0; py < y1; py++) {
      checkCancellation();
      for (var px = x0; px < x1; px++) {
        var fill = 0;
        var outline = 0;
        for (final oy in _samples) {
          for (final ox in _samples) {
            final dx = px + ox - x;
            final dy = py + oy - y;
            if (square) {
              if (dx >= 0 && dx < radius && dy >= 0 && dy < radius) fill++;
            } else {
              final distance = dx * dx + dy * dy;
              if (distance <= radius * radius) fill++;
              if (stroke > 0 &&
                  distance >= inner * inner &&
                  distance <= outer * outer) outline++;
            }
          }
        }
        final pixel = py * size + px;
        _blend(pixel, command.fill, fill);
        _blend(pixel, command.stroke, outline);
      }
    }
  }

  void polygon(ShapePolygonCommand command) {
    if (isVisibleColor(command.fill)) _fillRings(command.rings, command.fill);
    if (isVisibleColor(command.outline) && command.strokeWidth > 0) {
      stroke(command.rings.first, command.outline, command.strokeWidth,
          closed: true);
    }
  }

  void _fillRings(List<Float32List> rings, int color) {
    var minY = double.infinity;
    var maxY = -double.infinity;
    for (final ring in rings) {
      for (var i = 1; i < ring.length; i += 2) {
        minY = math.min(minY, ring[i]);
        maxY = math.max(maxY, ring[i]);
      }
    }
    if (minY > maxY) return;
    final coverage = Uint8List(size);
    for (var y = minY.floor().clamp(0, size);
        y < maxY.ceil().clamp(0, size);
        y++) {
      checkCancellation();
      coverage.fillRange(0, size, 0);
      for (final sample in _samples) {
        final line = y + sample;
        final crossings = <(double, int)>[];
        for (final ring in rings) {
          var j = ring.length - 2;
          for (var i = 0; i < ring.length; i += 2) {
            final a = ring[j + 1];
            final b = ring[i + 1];
            if ((a <= line && b > line) || (b <= line && a > line)) {
              final x = ring[j] + (line - a) / (b - a) * (ring[i] - ring[j]);
              crossings.add((x, b > a ? 1 : -1));
            }
            j = i;
          }
        }
        crossings.sort((a, b) => a.$1.compareTo(b.$1));
        var winding = 0;
        var previous = 0.0;
        for (final (x, direction) in crossings) {
          if (winding != 0 && x > previous) {
            final begin = (2 * previous - 0.5).ceil().clamp(0, size * 2);
            final end = (2 * x - 0.5).ceil().clamp(0, size * 2);
            for (var i = begin; i < end; i++) {
              coverage[i ~/ 2]++;
            }
          }
          winding += direction;
          previous = x;
        }
      }
      for (var x = 0; x < size; x++) {
        _blend(y * size + x, color, coverage[x]);
      }
    }
  }

  void stroke(Float32List points, int color, double width,
      {bool closed = false}) {
    if (points.length < 4 || width <= 0 || !isVisibleColor(color)) return;
    final radius = width / 2;
    final radiusSquared = radius * radius;
    final visited = _visited..clear();
    final count = points.length ~/ 2;
    for (var i = 0; i < (closed ? count : count - 1); i++) {
      checkCancellation();
      final j = (i + 1) % count;
      final ax = points[i * 2];
      final ay = points[i * 2 + 1];
      final bx = points[j * 2];
      final by = points[j * 2 + 1];
      final dx = bx - ax;
      final dy = by - ay;
      final lengthSquared = dx * dx + dy * dy;
      final x0 = (math.min(ax, bx) - radius).floor().clamp(0, size);
      final y0 = (math.min(ay, by) - radius).floor().clamp(0, size);
      final x1 = (math.max(ax, bx) + radius).ceil().clamp(0, size);
      final y1 = (math.max(ay, by) + radius).ceil().clamp(0, size);
      for (var y = y0; y < y1; y++) {
        for (var x = x0; x < x1; x++) {
          final pixel = y * size + x;
          final prior = _strokeMask[pixel];
          if (prior == 15) continue;
          var mask = prior;
          for (var sample = 0; sample < 4; sample++) {
            final bit = 1 << sample;
            if (mask & bit != 0) continue;
            final px = x + _samples[sample % 2] - ax;
            final py = y + _samples[sample ~/ 2] - ay;
            final fraction = lengthSquared == 0
                ? 0.0
                : ((px * dx + py * dy) / lengthSquared).clamp(0.0, 1.0);
            final ex = px - fraction * dx;
            final ey = py - fraction * dy;
            if (ex * ex + ey * ey <= radiusSquared) mask |= bit;
          }
          if (prior == 0 && mask != 0) visited.add(pixel);
          _strokeMask[pixel] = mask;
        }
      }
    }
    for (int i = 0; i < visited.size; i++) {
      final pixel = visited[i];
      _blend(pixel, color, _bits[_strokeMask[pixel]]);
      _strokeMask[pixel] = 0;
    }
  }
}
