import 'dart:typed_data';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('decodes at the requested size fully transparent', () {
    final image = MarkerTileImage.decodePng(TransparentTilePng.bytes(64))!;
    expect((image.width, image.height), (64, 64));
    expect(image.rgba, everyElement(0));
  });
  test(
      'encodes once and reuses',
      () => expect(
          TransparentTilePng.bytes(256), same(TransparentTilePng.bytes(256))));
  test('clamps unreasonable sizes', () {
    expect(TransparentTilePng.bytes(-1), same(TransparentTilePng.bytes(1)));
    final header = ByteData.sublistView(TransparentTilePng.bytes(1000000));
    expect(header.getUint32(16), 4096);
    expect(header.getUint32(20), 4096);
  });
}
