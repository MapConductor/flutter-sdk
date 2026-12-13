import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'tile_png_deflate_store.dart' as store;

/// Pure-Dart deflate (package:archive) where `dart:io`'s zlib is missing.
/// Level 1 (fast): tiles are mostly runs of transparent pixels, where the fast
/// matcher already gets most of the size back at a fraction of the time.
Uint8List compressZlib(Uint8List bytes) {
  try {
    return const ZLibEncoder().encodeBytes(bytes, level: 1);
  } catch (_) {
    return store.compressZlib(bytes);
  }
}

final _emptyRows = <int, Uint8List>{};

Uint8List compressEmptyRows(int size) => _emptyRows[size] ??=
    compressZlib(Uint8List((size * 4 + 1) * size));
