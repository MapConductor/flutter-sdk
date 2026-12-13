import 'tile_png_encoder.dart';
import 'dart:typed_data';

const _transparentTilePng = [
  137,
  80,
  78,
  71,
  13,
  10,
  26,
  10,
  0,
  0,
  0,
  13,
  73,
  72,
  68,
  82,
  0,
  0,
  0,
  1,
  0,
  0,
  0,
  1,
  8,
  6,
  0,
  0,
  0,
  31,
  21,
  196,
  137,
  0,
  0,
  0,
  11,
  73,
  68,
  65,
  84,
  8,
  215,
  99,
  96,
  0,
  2,
  0,
  0,
  5,
  0,
  1,
  226,
  38,
  5,
  155,
  0,
  0,
  0,
  0,
  73,
  69,
  78,
  68,
  174,
  66,
  96,
  130,
];

Uint8List get transparentTilePng => Uint8List.fromList(_transparentTilePng);

abstract final class TransparentTilePng {
  static final _cache = <int, Uint8List>{};
  static Uint8List bytes(int size) {
    final clamped = size.clamp(1, 4096);
    return _cache.putIfAbsent(
        clamped,
        () => clamped == 1
            ? transparentTilePng
            : TilePngEncoder.transparent(clamped));
  }
}
