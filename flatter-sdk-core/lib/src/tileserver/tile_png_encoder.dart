import 'dart:convert';
import 'dart:typed_data';
import 'scratch_pool.dart';

import 'tile_png_deflate_store.dart'
    if (dart.library.io) 'tile_png_deflate_io.dart'
    if (dart.library.js_interop) 'tile_png_deflate_web.dart' as platform;

Uint8List encodeTilePng(int width, int height, Uint8List rgba) {
  final png = TilePngEncoder.encode(rgba, width, height, false);
  if (png == null) throw ArgumentError('Invalid RGBA dimensions');
  return png;
}

abstract final class TilePngEncoder {
  static Uint8List transparent(int size) =>
      _png(size, size, platform.compressEmptyRows(size));
  static Uint8List _png(int width, int height, Uint8List compressed) {
    final output = BytesBuilder(copy: false)
      ..add(const [137, 80, 78, 71, 13, 10, 26, 10]);
    final header = ByteData(13)
      ..setUint32(0, width)
      ..setUint32(4, height)
      ..setUint8(8, 8)
      ..setUint8(9, 6);
    _chunk(output, 'IHDR', header.buffer.asUint8List());
    _chunk(output, 'IDAT', compressed);
    _chunk(output, 'IEND', Uint8List(0));
    return output.takeBytes();
  }

  static final _scanlines = ScratchPool<Uint8List>();

  /// Encodes RGBA8 pixels. Set [premultiplied] when the colour channels are
  /// scaled by alpha: PNG stores straight alpha. Null when the dimensions do
  /// not fit [buffer]. [buffer] itself is left unchanged.
  static Uint8List? encode(
      Uint8List buffer, int width, int height, bool premultiplied) {
    final stride = width * 4;
    if (width <= 0 || height <= 0) return null;
    if (buffer.length < stride * height) return null;
    final rgba = buffer;
    final length = (stride + 1) * height;
    final scanlines =
        _scanlines.acquire((b) => b.length == length) ?? Uint8List(length);
    try {
      for (var y = 0; y < height; y++) {
        final start = y * (stride + 1) + 1;
        scanlines[start - 1] = 0;
        scanlines.setRange(start, start + stride, rgba, y * stride);
        if (premultiplied) {
          for (int i = start; i < start + stride; i += 4) {
            final a = scanlines[i + 3];
            if (a == 255) continue;
            for (int c = i; c < i + 3; c++) {
              scanlines[c] = a == 0
                  ? 0
                  : ((scanlines[c] * 255 + a ~/ 2) ~/ a).clamp(0, 255);
            }
          }
        }
      }

      return _png(width, height, platform.compressZlib(scanlines));
    } finally {
      _scanlines.release(scanlines);
    }
  }
}

final _crcTable = Uint32List.fromList(List.generate(256, (index) {
  var value = index;
  for (var i = 0; i < 8; i++) {
    value = (value >>> 1) ^ (value.isOdd ? 0xedb88320 : 0);
  }
  return value;
}));

void _chunk(BytesBuilder output, String type, Uint8List data) {
  final name = ascii.encode(type);
  var crc = 0xffffffff;
  for (final values in [name, data]) {
    for (final byte in values) {
      crc = (crc >>> 8) ^ _crcTable[(crc ^ byte) & 255];
    }
  }
  output
    ..add((ByteData(4)..setUint32(0, data.length)).buffer.asUint8List())
    ..add(name)
    ..add(data)
    ..add((ByteData(4)..setUint32(0, crc ^ 0xffffffff)).buffer.asUint8List());
}
