import 'dart:typed_data';

import 'package:archive/archive.dart';

/// Pure-Dart zlib (package:archive) where `dart:io`'s zlib is missing. Same
/// contract as the IO version: exactly [size] bytes or null.
Uint8List? inflateMarkerPng(Uint8List compressed, int size) {
  try {
    final bytes = const ZLibDecoder()
        .decodeBytes(compressed, throwOnError: true, maxOutputSize: size + 1);
    return bytes.length == size ? bytes : null;
  } catch (_) {
    return null;
  }
}
