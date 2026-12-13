import 'dart:collection';

import 'overlay_collector.dart';

Map<String, T> copyOverlayStates<T>(Map<String, T> current) => Map.of(current);

Set<String> overlayStateIds(Iterable<ComponentState> states) =>
    {for (final state in states) state.id};

/// A list-backed membership generation. Lookups build the index on demand.
class OverlayStateList<T extends ComponentState> extends MapBase<String, T> {
  OverlayStateList(this._list);

  final List<T> _list;
  Map<String, T>? _indexed;
  bool _written = false;

  Map<String, T> get _index =>
      _indexed ??= {for (final state in _list) state.id: state};

  List<T> states() => _written ? _index.values.toList() : _list;

  void forEachState(void Function(T) action) => states().forEach(action);

  Set<String> get ids => _index.keys.toSet();

  @override
  int get length => _written ? _index.length : _list.length;

  @override
  Iterable<String> get keys => _index.keys;

  @override
  T? operator [](Object? key) => _index[key];
  T? get(String key) => _index[key];

  @override
  bool containsKey(Object? key) => _index.containsKey(key);

  @override
  void operator []=(String key, T value) {
    put(key, value);
  }

  T? put(String key, T value) {
    _written = true;
    final previous = _index[key];
    _index[key] = value;
    return previous;
  }

  @override
  T? remove(Object? key) {
    _written = true;
    return _index.remove(key);
  }

  @override
  void clear() {
    _written = true;
    _index.clear();
  }
}
