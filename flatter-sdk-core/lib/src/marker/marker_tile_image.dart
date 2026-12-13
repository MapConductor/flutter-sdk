import 'dart:typed_data';

import 'marker_tile_inflate_stub.dart'
    if (dart.library.io) 'marker_tile_inflate_io.dart'
    if (dart.library.js_interop) 'marker_tile_inflate_web.dart' as platform;

class MarkerTileImage {
  MarkerTileImage(this.width, this.height, Uint8List rgba)
      : rgba = Uint8List.fromList(rgba) {
    if (width <= 0 || height <= 0 || rgba.length != width * height * 4) {
      throw ArgumentError('Invalid marker image dimensions');
    }
  }

  final int width;
  final int height;
  final Uint8List rgba;

  /// Decodes the non-interlaced, 8-bit PNGs emitted by native icon renderers.
  static MarkerTileImage? decodePng(Uint8List bytes) {
    const signature = [137, 80, 78, 71, 13, 10, 26, 10];
    if (bytes.length < 33) return null;
    for (var i = 0; i < signature.length; i++) {
      if (bytes[i] != signature[i]) return null;
    }
    final reader = ByteData.sublistView(bytes);
    if (reader.getUint32(8) != 13 || reader.getUint32(12) != 0x49484452)
      return null;
    final width = reader.getUint32(16);
    final height = reader.getUint32(20);
    if (width == 0 ||
        height == 0 ||
        width > 4096 ||
        height > 4096 ||
        width * height > 4194304 ||
        bytes[24] != 8 ||
        bytes[26] != 0 ||
        bytes[27] != 0 ||
        bytes[28] != 0) return null;
    final colorType = bytes[25];
    final channels = switch (colorType) {
      0 || 3 => 1,
      2 => 3,
      4 => 2,
      6 => 4,
      _ => 0,
    };
    if (channels == 0) return null;
    final compressed = BytesBuilder(copy: false);
    Uint8List? palette;
    Uint8List? transparency;
    var ended = false;
    for (var at = 33; at + 12 <= bytes.length;) {
      final length = reader.getUint32(at);
      final type = reader.getUint32(at + 4);
      final end = at + 8 + length;
      if (end + 4 > bytes.length) return null;
      final chunk = Uint8List.sublistView(bytes, at + 8, end);
      if (type == 0x49444154) compressed.add(chunk); // IDAT
      if (type == 0x504c5445) palette = chunk; // PLTE
      if (type == 0x74524e53) transparency = chunk; // tRNS
      if (type == 0x49454e44) {
        ended = true;
        break;
      }
      at = end + 4;
    }
    if (!ended || compressed.isEmpty || (colorType == 3 && palette == null))
      return null;
    final stride = width * channels;
    final scanlines = platform.inflateMarkerPng(
        compressed.takeBytes(), (stride + 1) * height);
    if (scanlines == null) return null;
    final rgba = Uint8List(width * height * 4);
    final transparent =
        transparency == null ? null : ByteData.sublistView(transparency);
    var above = Uint8List(stride);
    var row = Uint8List(stride);
    var input = 0;
    var output = 0;
    for (var y = 0; y < height; y++) {
      final filter = scanlines[input++];
      if (filter > 4) return null;
      for (var i = 0; i < stride; i++) {
        final left = i < channels ? 0 : row[i - channels];
        final upperLeft = i < channels ? 0 : above[i - channels];
        final predictor = switch (filter) {
          1 => left,
          2 => above[i],
          3 => (left + above[i]) ~/ 2,
          4 => _paeth(left, above[i], upperLeft),
          _ => 0,
        };
        row[i] = (scanlines[input++] + predictor) & 255;
      }
      for (var x = 0; x < stride; x += channels) {
        final value = row[x];
        var alpha = 255;
        if (colorType == 3) {
          final base = value * 3;
          if (base + 2 >= palette!.length) return null;
          rgba[output++] = palette[base];
          rgba[output++] = palette[base + 1];
          rgba[output++] = palette[base + 2];
          if (transparency != null && value < transparency.length)
            alpha = transparency[value];
        } else if (colorType == 2 || colorType == 6) {
          final g = row[x + 1];
          final b = row[x + 2];
          rgba[output++] = value;
          rgba[output++] = g;
          rgba[output++] = b;
          if (colorType == 6) {
            alpha = row[x + 3];
          } else if (transparent != null &&
              transparent.lengthInBytes >= 6 &&
              value == transparent.getUint16(0) &&
              g == transparent.getUint16(2) &&
              b == transparent.getUint16(4)) {
            alpha = 0;
          }
        } else {
          rgba[output++] = value;
          rgba[output++] = value;
          rgba[output++] = value;
          if (colorType == 4) {
            alpha = row[x + 1];
          } else if (transparent != null &&
              transparent.lengthInBytes >= 2 &&
              value == transparent.getUint16(0)) {
            alpha = 0;
          }
        }
        rgba[output++] = alpha;
      }
      (row, above) = (above, row);
    }
    return MarkerTileImage(width, height, rgba);
  }
}

int _paeth(int left, int above, int upperLeft) {
  final p = left + above - upperLeft;
  final a = (p - left).abs();
  final b = (p - above).abs();
  final c = (p - upperLeft).abs();
  if (a <= b && a <= c) return left;
  return b <= c ? above : upperLeft;
}
