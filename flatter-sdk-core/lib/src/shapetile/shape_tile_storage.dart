import '../internal_map_conductor_api.dart';
import 'dart:math' as math;
import 'dart:typed_data';

import 'shape_tile_renderer.dart' show ShapeTilePainter;

/// Each renderer model owns one reference. Readers can retain a snapshot.
@InternalMapConductorApi()
abstract class ShapeTileStorage<T extends Object> {
  int _references = 1;
  int get size;
  double get maxStroke;
  T? operator [](int index);
  List<double>? bbox(int index);
  StorageOrder? get storageOrder => null;
  ShapeTileStorage<T> updated(List<(int, T?)> updates);
  void forEachItem(List<int> indices, void Function() checkCancelled,
      void Function(int, T?) action) {
    for (final (k, index) in indices.indexed) {
      if (k % 4096 == 0) checkCancelled();
      action(k, this[index]);
    }
  }

  void retain() {
    if (_references <= 0) throw StateError('Geometry storage already closed');
    _references++;
  }

  void release() {
    if (_references <= 0) throw StateError('Geometry storage already closed');
    if (--_references == 0) close();
  }

  void close() {}
}

@InternalMapConductorApi()
class MemoryShapeTileStorage<T extends Object> extends ShapeTileStorage<T> {
  MemoryShapeTileStorage(List<T?> items, this._painter)
      : _items = List<T?>.of(items),
        _boxes = [
          for (final item in items) item == null ? null : _painter.bbox(item)
        ],
        maxStroke = items.whereType<T>().fold<double>(
            0, (w, item) => math.max(w, _painter.strokeWidth(item)));
  MemoryShapeTileStorage._(
      this._items, this._boxes, this.maxStroke, this._painter);
  final ShapeTilePainter<T, Object> _painter;
  final List<T?> _items;
  final List<List<double>?> _boxes;
  @override
  final double maxStroke;
  @override
  int get size => _items.length;
  @override
  T? operator [](int index) =>
      index >= 0 && index < size ? _items[index] : null;
  @override
  List<double>? bbox(int index) =>
      index >= 0 && index < size ? _boxes[index] : null;
  @override
  MemoryShapeTileStorage<T> updated(List<(int, T?)> updates) {
    final items = List<T?>.of(_items), boxes = List<List<double>?>.of(_boxes);
    var widest = maxStroke;
    for (final (i, v) in updates) {
      if (i < 0 || i >= size) continue;
      items[i] = v;
      boxes[i] = v == null ? null : _painter.bbox(v);
      if (v != null) widest = math.max(widest, _painter.strokeWidth(v));
    }
    return MemoryShapeTileStorage._(items, boxes, widest, _painter);
  }
}

/// Maps draw order to the order in which geometry is stored.
@InternalMapConductorApi()
class StorageOrder {
  StorageOrder(this.indexAt) : positionOf = Int32List(indexAt.length) {
    for (var position = 0; position < indexAt.length; position++) {
      positionOf[indexAt[position]] = position;
    }
  }

  final Int32List indexAt;
  final Int32List positionOf;

  static StorageOrder sortedBy(int size, int Function(int) keyOf) {
    final keys = Uint32List(size);
    var from = Int32List(size);
    var to = Int32List(size);
    for (var i = 0; i < size; i++) {
      from[i] = i;
      keys[i] = keyOf(i) & 0xffffff;
    }
    final counts = Int32List(4096);
    for (final shift in [0, 12]) {
      counts.fillRange(0, counts.length, 0);
      for (final i in from) {
        counts[(keys[i] >> shift) & 4095]++;
      }
      var sum = 0;
      for (var bucket = 0; bucket < counts.length; bucket++) {
        final count = counts[bucket];
        counts[bucket] = sum;
        sum += count;
      }
      for (final i in from) {
        to[counts[(keys[i] >> shift) & 4095]++] = i;
      }
      (from, to) = (to, from);
    }
    return StorageOrder(from);
  }

  static int mortonCellKey(double latitude, double longitude) {
    final x = (longitude + 180) / 360;
    final sin = math.sin(latitude.clamp(-85.0, 85.0) * math.pi / 180);
    final y = 0.5 - math.log((1 + sin) / (1 - sin)) / (4 * math.pi);
    final cx = (x * 4096).floor().clamp(0, 4095);
    final cy = (y * 4096).floor().clamp(0, 4095);
    var key = 0;
    for (var bit = 0; bit < 12; bit++) {
      key |= ((cx >> bit) & 1) << (2 * bit);
      key |= ((cy >> bit) & 1) << (2 * bit + 1);
    }
    return key;
  }
}
