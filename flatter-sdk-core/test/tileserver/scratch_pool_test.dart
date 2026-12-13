import 'dart:typed_data';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('scratch buffers are bounded and reject mismatched capacities', () {
    final pool = ScratchPool<int>(capacity: 2);
    expect(pool.release(8), isTrue);
    expect(pool.release(4), isTrue);
    expect(pool.release(12), isFalse);
    expect(pool.acquire((v) => v >= 8), 8);
    expect(pool.size, 0);
    expect(pool.acquire(), isNull);
  });

  test('holds only the configured number of buffers', () {
    final pool = ScratchPool<Uint8List>(capacity: 2);
    expect(List.generate(10, (_) => pool.release(Uint8List(1))),
        [true, true, ...List.filled(8, false)]);
    expect(pool.size, 2);
  });
  test('returns the same buffer only once', () {
    final pool = ScratchPool<Uint8List>(capacity: 2);
    final item = Uint8List(4);
    pool.release(item);
    expect(pool.acquire(), same(item));
    expect(pool.acquire(), isNull);
  });
  test('drops buffers too small for the next request', () {
    final pool = ScratchPool<Uint8List>(capacity: 2);
    pool.release(Uint8List(4));
    expect(pool.acquire((b) => b.length >= 8), isNull);
    expect(pool.size, 0);
    expect(pool.release(Uint8List(8)), isTrue);
    expect(pool.acquire((b) => b.length >= 8), isNotNull);
  });
}
