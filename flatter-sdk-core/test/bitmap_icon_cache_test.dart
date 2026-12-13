import 'dart:async';
import 'dart:typed_data';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart' hide Offset;

BitmapIcon icon() => BitmapIcon(
  bitmap: Uint8List(4),
  anchor: const Offset(0, 0),
  size: const Size(1, 1),
);

void main() {
  tearDown(BitmapIconCache.clear);
  test('duplicate puts retain first icon until last reference drops', () {
    final first = icon();
    BitmapIconCache.refCountUp(7);
    BitmapIconCache.put(7, first);
    BitmapIconCache.put(7, icon());
    BitmapIconCache.refCountUp(7);
    BitmapIconCache.refCountDown(7);
    BitmapIconCache.refCountDown(7);
    expect(BitmapIconCache.get(7), same(first));
    BitmapIconCache.refCountDown(7);
    expect(BitmapIconCache.get(7), isNull);
    BitmapIconCache.refCountDown(7);
  });
  test(
    'clear invalidates pending draws without cancelling the new one',
    () async {
      final old = Completer<BitmapIcon>(), next = Completer<BitmapIcon>();
      final a = BitmapIconCache.getOrCreate('a', () => old.future);
      BitmapIconCache.put(1, icon());
      BitmapIconCache.clear();
      expect(BitmapIconCache.get(1), isNull);
      final b = BitmapIconCache.getOrCreate('a', () => next.future);
      old.complete(icon());
      await a;
      expect(
        BitmapIconCache.getOrCreate('a', () => throw StateError('duplicate')),
        same(b),
      );
      next.complete(icon());
      await b;
    },
  );
}
