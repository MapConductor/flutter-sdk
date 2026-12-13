import 'dart:async';
import 'dart:typed_data';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('copy recalculates ID or uses explicitly supplied ID', () {
    final bounds = GeoRectBounds(
      southWest: const GeoPoint.fromLatLong(35, 139),
      northEast: const GeoPoint.fromLatLong(36, 140),
    );
    final image = transparentTilePng;
    final original = GroundImageState(bounds: bounds, image: image, id: 'g1');
    expect(original.copy(opacity: 0.25).id,
        GroundImageState(bounds: bounds, image: image, opacity: 0.25).id);
    expect(original.copy(opacity: 0.25).id, isNot('g1'));
    expect(original.copy(id: 'g1', opacity: 0.25).id, 'g1');
  });

  test('a stale image load cannot overwrite the current image', () async {
    final first = Completer<Uint8List?>();
    final second = Completer<Uint8List?>();
    addTearDown(RemoteImageLoader.resetForTest);
    RemoteImageLoader.fetch =
        (url) => url == 'first' ? first.future : second.future;
    final state = GroundImageState.fromUrl(
      bounds: GeoRectBounds(),
      imageUrl: 'first',
    );
    state.imageUrl = 'second';
    first.complete(Uint8List.fromList([1]));
    await Future<void>.delayed(Duration.zero);
    expect(state.image, orderedEquals(transparentTilePng));
    second.complete(Uint8List.fromList([2]));
    await Future<void>.delayed(Duration.zero);
    expect(state.image, [2]);
    expect(state.imageUrl, 'second');
    state.image = transparentTilePng;
    expect(state.imageUrl, isNull);
  });
}
