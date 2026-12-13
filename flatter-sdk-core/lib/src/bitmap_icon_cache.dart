import 'dart:collection';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';

/// LRU of decoded-size equivalents. Concurrent requests share one rasterization.
abstract final class BitmapIconCache {
  static const maxBytes = 32 * 1024 * 1024;
  static final _entries = LinkedHashMap<Object, BitmapIcon>();
  static final _pending = <Object, Future<BitmapIcon>>{};
  static int _bytes = 0;
  static final _counts = <int, int>{};
  static int _generation = 0;

  static void put(int id, BitmapIcon bitmapIcon) {
    final count = _counts[id] ?? 0;
    _counts[id] = count + 1;
    if (count == 0) _store(id, bitmapIcon);
  }

  static void refCountUp(int id) {
    final count = _counts[id];
    if (count != null) _counts[id] = count + 1;
  }

  static BitmapIcon? get(int id) =>
      _counts.containsKey(id) ? _lookup(id) : null;

  static void refCountDown(int id) {
    final count = _counts[id];
    if (count == null) return;
    if (count > 1) {
      _counts[id] = count - 1;
      return;
    }
    _counts.remove(id);
    final removed = _entries.remove(id);
    if (removed != null) _bytes -= _cost(removed);
  }

  static void clear() {
    _generation++;
    _counts.clear();
    _entries.clear();
    _pending.clear();
    _bytes = 0;
  }

  static BitmapIcon? _lookup(Object key) {
    final cached = _entries.remove(key);
    if (cached != null) _entries[key] = cached;
    return cached;
  }

  static void _store(Object key, BitmapIcon value) {
    final previous = _entries.remove(key);
    if (previous != null) _bytes -= _cost(previous);
    _entries[key] = value;
    _bytes += _cost(value);
    while (_bytes > maxBytes) {
      final oldest = _entries.keys.first;
      _counts.remove(oldest);
      _bytes -= _cost(_entries.remove(oldest)!);
    }
  }

  static int _cost(BitmapIcon b) => b.bitmap.length < 24
      ? b.bitmap.length
      : (_dimension(b, 16) * _dimension(b, 20) * 4);
  static int _dimension(BitmapIcon b, int i) =>
      b.bitmap.buffer.asByteData(b.bitmap.offsetInBytes).getUint32(i);
  static Future<BitmapIcon> getOrCreate(
    Object key,
    Future<BitmapIcon> Function() draw,
  ) {
    final cached = _lookup(key);
    if (cached != null) return Future.value(cached);
    final generation = _generation;
    return _pending.putIfAbsent(
      key,
      () => draw()
          .then((value) {
            if (generation == _generation && !_entries.containsKey(key))
              _store(key, value);
            return value;
          })
          .whenComplete(() {
            if (generation == _generation) _pending.remove(key);
          }),
    );
  }
}
