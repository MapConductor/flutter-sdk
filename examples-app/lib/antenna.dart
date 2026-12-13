import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';

const carrierNames = ['AT&T', 'T-Mobile / Sprint', 'Verizon', 'Others'];
const carrierColors = [0xff2563eb, 0xffdb2777, 0xffd97706, 0xff64748b];

/// Normalized Mercator coordinates indexed in a z8 grid. Keep the original
/// record number for picking and for the Android sample's z order.
class AntennaIndex {
  static const grid = 256;
  final Map<int, List<int>> buckets = {};
  final counts = List.filled(4, 0);
  final Float64List xy;
  final Float32List radius;
  final Uint8List carrier;
  final ByteData data;
  AntennaIndex._(this.data, int n)
    : xy = Float64List(2 * n),
      radius = Float32List(n),
      carrier = Uint8List(n);
  factory AntennaIndex(ByteData bytes) {
    if (bytes.lengthInBytes < 8 || bytes.getUint32(0) != 0x4d434345)
      throw const FormatException('MCCE');
    final n = bytes.getUint32(4, Endian.little);
    if (bytes.lengthInBytes != 8 + 16 * n)
      throw const FormatException('MCCE length');
    final index = AntennaIndex._(bytes, n);
    for (int i = 0; i < n; i++) {
      final p = 8 + 16 * i;
      final lat = bytes.getInt32(p, Endian.little) / 1e5,
          lon = bytes.getInt32(p + 4, Endian.little) / 1e5;
      final c = bytes.getInt32(p + 12, Endian.little) ~/ 1000;
      if (c < 0 || c >= 4 || lat.abs() > 85 || lon.abs() > 180)
        throw FormatException('Invalid antenna $i');
      final angle = lat * math.pi / 180;
      final x = (lon + 180) / 360,
          y = .5 - math.log(math.tan(math.pi / 4 + angle / 2)) / (2 * math.pi);
      index.xy[i * 2] = x;
      index.xy[i * 2 + 1] = y;
      index.radius[i] =
          500 / (2 * WEB_MERCATOR_MAX_EXTENT_METERS * math.cos(angle));
      index.carrier[i] = c;
      index.counts[c]++;
      (index.buckets[(y * grid).floor() * grid + (x * grid).floor()] ??= [])
          .add(i);
    }
    return index;
  }
  Iterable<int> find(
    double left,
    double top,
    double right,
    double bottom,
    int mask,
  ) sync* {
    final x0 = math.max(0, (left * grid).floor()),
        x1 = math.min(grid - 1, (right * grid).floor());
    final y0 = math.max(0, (top * grid).floor()),
        y1 = math.min(grid - 1, (bottom * grid).floor());
    for (int y = y0; y <= y1; y++) {
      for (int x = x0; x <= x1; x++) {
        final rows = buckets[y * grid + x];
        if (rows == null) continue;
        for (final i in rows) {
          if (mask & (1 << carrier[i]) == 0) continue;
          final a = xy[2 * i], b = xy[2 * i + 1];
          if (a >= left && a <= right && b >= top && b <= bottom) yield i;
        }
      }
    }
  }

  int? pick(GeoPointInterface point, int mask) {
    final p = WebMercator.project(point);
    final x = .5 + p.x / (2 * WEB_MERCATOR_MAX_EXTENT_METERS),
        y = .5 - p.y / (2 * WEB_MERCATOR_MAX_EXTENT_METERS);
    int? result;
    for (final i in find(x - .001, y - .001, x + .001, y + .001, mask)) {
      final dx = xy[i * 2] - x, dy = xy[i * 2 + 1] - y;
      if (dx * dx + dy * dy <= radius[i] * radius[i] &&
          (result == null || i > result))
        result = i;
    }
    return result;
  }
}

class AntennaTiles extends TileProviderInterface {
  AntennaTiles(this.index, this.mask);
  final AntennaIndex index;
  final int mask;
  int drawn = 0;
  @override
  Future<Uint8List> renderTile(
    TileRequest request, {
    bool Function()? isCancelled,
  }) async {
    final n = 1 << request.z;
    const size = 256;
    final world = n * size;
    final x = request.x / n, y = request.y / n;
    // Include centers outside the tile to avoid clipped circles at joins.
    final pad = .00015 + 1 / world;
    final ids =
        index
            .find(x - pad, y - pad, x + 1 / n + pad, y + 1 / n + pad, mask)
            .toList()
          ..sort();
    if (ids.isEmpty || isCancelled?.call() == true) return transparentTilePng;
    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    final fills = [
      for (final color in carrierColors)
        ui.Paint()..color = ui.Color(color).withValues(alpha: .65),
    ];
    final strokes = [
      for (final color in carrierColors)
        ui.Paint()
          ..color = ui.Color(color).withValues(alpha: .35)
          ..style = ui.PaintingStyle.stroke
          ..strokeWidth = .5,
    ];
    // Subpixel circles at national scale are batched by carrier.
    final groups = List.generate(4, (_) => <double>[]);
    for (final i in ids) {
      final cx = (index.xy[2 * i] - x) * world,
          cy = (index.xy[2 * i + 1] - y) * world;
      final r = index.radius[i] * world, c = index.carrier[i];
      if (r < .5) {
        groups[c]
          ..add(cx)
          ..add(cy);
        continue;
      }
      final point = ui.Offset(cx, cy);
      canvas.drawCircle(point, r, fills[c]);
      canvas.drawCircle(point, r, strokes[c]);
    }
    for (int c = 0; c < 4; c++) {
      if (groups[c].isNotEmpty)
        canvas.drawRawPoints(
          ui.PointMode.points,
          Float32List.fromList(groups[c]),
          fills[c]..strokeWidth = 1,
        );
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(size, size);
    picture.dispose();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      drawn++;
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }
}
