import 'scratch_pool_capacity_stub.dart'
    if (dart.library.io) 'scratch_pool_capacity_io.dart';

/// Per-isolate LIFO pool. Discard incompatible buffers during acquisition.
class ScratchPool<T extends Object> {
  static final DEFAULT_CAPACITY = scratchPoolCapacity;
  ScratchPool({int? capacity}) : capacity = capacity ?? DEFAULT_CAPACITY {
    if (this.capacity < 0) throw ArgumentError.value(this.capacity, 'capacity');
  }
  final int capacity;
  final _items = <T>[];
  int get size => _items.length;
  T? acquire([bool Function(T) accept = _acceptAll]) {
    while (_items.isNotEmpty) {
      final item = _items.removeLast();
      if (accept(item)) return item;
    }
    return null;
  }

  bool release(T item) {
    if (size >= capacity) return false;
    _items.add(item);
    return true;
  }
}

bool _acceptAll(Object _) => true;
