import 'dart:typed_data';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flatter_sdk_core/src/tileserver/tile_png_encoder.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
      'Ground image clips to bounds, caches tiles and resets opacity on update',
      () {
    final state = GroundImageState(
        bounds: GeoRectBounds(
            southWest: const GeoPoint.fromLatLong(-80, -90),
            northEast: const GeoPoint.fromLatLong(80, 90)),
        image: encodeTilePng(1, 1, Uint8List.fromList([255, 0, 0, 255])));
    final provider = GroundImageTileProvider(tileSize: 16);
    const req = TileRequest(x: 0, y: 0, z: 0);
    expect(provider.renderTile(req), isNull);
    provider.update(state);
    expect(provider.renderTile(req, isCancelled: () => true), isNull);
    final tile = provider.renderTile(req)!;
    expect(provider.renderTile(req), same(tile));
    final bytes = MarkerTileImage.decodePng(tile)!.rgba;
    const center = 4 * (8 * 16 + 8);
    expect(bytes.sublist(center, center + 4), [255, 0, 0, 255]);
    expect(bytes[3], 0);
    expect(provider.renderTile(const TileRequest(x: 0, y: 0, z: 3)), isNull);
    provider.update(state, opacity: .5);
    expect(
        MarkerTileImage.decodePng(provider.renderTile(req)!)!.rgba[center + 3],
        127);
  });
}
