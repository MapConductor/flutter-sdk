import 'dart:async';

import '../mutex.dart';
import '../overlay_collector.dart';
import 'shape_tile_set.dart';

class ShapeTiler<S extends ComponentState, T extends Object, G extends Object> {
  ShapeTiler({
    required this.tileSet,
    required this.canTile,
    required this.vertexCount,
    required this.shouldUseTiles,
    required this.onTemplate,
  }) {
    tileSet.onTemplateChanged = (template) => _mutex.withLock(() async {
          if (tileSet.template() == template && tileSet.ids().isNotEmpty) {
            await onTemplate(template, tileSet.tileSize);
          }
        });
  }

  final ShapeTileSet<S, T, G> tileSet;
  final bool Function(S) canTile;
  final int Function(List<S>) vertexCount;
  final bool Function(int count, int vertices) shouldUseTiles;
  final FutureOr<void> Function(String?, int) onTemplate;
  final _mutex = Mutex();
  List<S> _states = const [];
  int _generation = 0;
  bool _disposed = false;

  Future<Set<String>> route(List<S> data) =>
      _mutex.withLock(() => tileSet.renderer.activity.during(() async {
            if (_disposed) return <String>{};
            final generation = _generation;
            final tileable = tileSet.filterTileable(data, canTile);
            if (tileable.isEmpty ||
                !shouldUseTiles(tileable.length, vertexCount(tileable))) {
              tileSet.dispose();
              _states = const [];
              await onTemplate(null, tileSet.tileSize);
              return <String>{};
            }
            final template = await tileSet.setShapes(tileable);
            if (generation != _generation) return <String>{};
            _states = List.unmodifiable(
                tileable.where((state) => tileSet.has(state.id)));
            await onTemplate(template, tileSet.tileSize);
            return tileSet.ids();
          }));

  List<S> tiledStates() => _states;
  bool isTiled(String id) => tileSet.has(id);

  void update(S state) {
    tileSet.update(state);
    final index = _states.indexWhere((item) => item.id == state.id);
    if (index >= 0) {
      final next = _states.toList();
      next[index] = state;
      _states = List.unmodifiable(next);
    }
  }

  Future<void> reorder(S state) => _mutex.withLock(() async {
        if (_disposed || !isTiled(state.id)) return;
        final generation = _generation;
        final updated = <S>[];
        tileSet.visitSources(
            (item) => updated.add(item.id == state.id ? state : item));
        final template = await tileSet.setShapes(updated);
        if (generation != _generation) return;
        _states =
            List.unmodifiable(updated.where((item) => tileSet.has(item.id)));
        await onTemplate(template, tileSet.tileSize);
      });

  void remove(String id) {
    if (!tileSet.has(id)) return;
    tileSet.remove(id);
    _states = List.unmodifiable(_states.where((state) => state.id != id));
    if (_states.isEmpty) {
      final generation = _generation;
      unawaited(_mutex.withLock(() async {
        if (generation != _generation || _states.isNotEmpty) return;
        tileSet.dispose();
        await onTemplate(null, tileSet.tileSize);
      }));
    }
  }

  Future<void> clear() => _mutex.withLock(() async {
        if (_disposed) return;
        _clear();
        await onTemplate(null, tileSet.tileSize);
      });

  void _clear() {
    _generation++;
    tileSet.dispose();
    _states = const [];
  }

  void dispose() {
    _disposed = true;
    _clear();
  }
}
