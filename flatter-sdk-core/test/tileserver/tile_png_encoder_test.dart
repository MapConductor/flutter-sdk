import 'dart:typed_data';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flatter_sdk_core/src/tileserver/tile_png_encoder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('premultiplied RGBA becomes straight alpha without modifying input', () {
    final input =
        Uint8List.fromList([128, 64, 0, 128, 0, 0, 0, 0, 1, 2, 3, 255]);
    final bytes = TilePngEncoder.encode(input, 3, 1, true)!;
    expect(TilePngEncoder.encode(input, 4, 1, true), isNull);
    expect(MarkerTileImage.decodePng(bytes)!.rgba,
        [255, 128, 0, 128, 0, 0, 0, 0, 1, 2, 3, 255]);
    expect(input[0], 128);
  });
}
