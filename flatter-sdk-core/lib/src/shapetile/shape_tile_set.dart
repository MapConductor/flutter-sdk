import 'dart:typed_data';
import '../internal_map_conductor_api.dart';
import 'dart:async';

import '../overlay_collector.dart';
import '../tileserver/local_tile_server.dart';
import 'shape_tile_renderer.dart';
import 'shape_tile_storage.dart';

@InternalMapConductorApi()
class ShapeTileSet<S extends ComponentState, T extends Object,
    G extends Object> {
  ShapeTileSet({
    required String routePrefix,
    required this.server,
    required this.renderer,
    required this.zIndexOf,
    required this.toTile,
    this.canTile,
    this.createStorage,
    this.canReuse,
    this.snapshotOf,
  }) : routeId = '$routePrefix-${++_nextRouteId}';

  static int _nextRouteId = 0;
  static const UPDATE_COALESCE = Duration(milliseconds: 16);
  final String routeId;
  final LocalTileServer server;
  final ShapeTileRenderer<T, G> renderer;
  final int Function(S) zIndexOf;
  final T? Function(S) toTile;
  final bool Function(S)? canTile;
  final ShapeTileStorage<T>? Function(List<S>)? createStorage;

  final bool Function(S, T)? canReuse;
  final Object? Function(S)? snapshotOf;
  List<Object?> _snapshots = [];
  List<int> _sourceZ = [];

  List<S> filterTileable(List<S> states, bool Function(S) canTile) {
    final snapshot = snapshotOf;
    if (snapshot == null) return states.where(canTile).toList();
    return states.where((state) {
      final index = _slots[state.id];
      return (index != null &&
              _snapshots[index] != null &&
              identical(_snapshots[index], snapshot(state))) ||
          canTile(state);
    }).toList();
  }

  bool _reuse(List<S> ordered, List<int> z, List<Object?> snapshots) {
    final matches = canReuse;
    if (!_registered || matches == null) return false;
    final mask = Uint8List(_states.length);
    final slots = <int>[], unknown = <int>[];
    var previous = -1;
    for (var k = 0; k < ordered.length; k++) {
      final slot = _slots[ordered[k].id];
      if (slot == null || slot <= previous || _sourceZ[slot] != z[k])
        return false;
      if (snapshots[k] == null || !identical(_snapshots[slot], snapshots[k]))
        unknown.add(k);
      mask[slot] = 1;
      slots.add(slot);
      previous = slot;
    }
    if (unknown.isNotEmpty) {
      var ok = true;
      renderer.forEachItem([for (final k in unknown) slots[k]], () {},
          (j, item) {
        if (item == null || !matches(ordered[unknown[j]], item)) ok = false;
      });
      if (!ok) return false;
    }
    // Keep the geometry for reactivation, but release hidden handlers.
    for (var i = 0; i < mask.length; i++) {
      if (mask[i] == 0) _states[i] = null;
    }
    for (var k = 0; k < slots.length; k++) {
      _states[slots[k]] = ordered[k];
      _snapshots[slots[k]] = snapshots[k];
    }
    renderer.setActiveItems(mask);
    _cancelPending();
    _version++;
    return true;
  }

  int get tileSize => renderer.tileSize;
  FutureOr<void> Function(String template)? onTemplateChanged;

  final _slots = <String, int>{};
  List<S?> _states = [];
  final _pending = <String, S>{};
  Timer? _flushTimer;
  int _version = 0;
  bool _registered = false;

  Set<String> ids() => Set.unmodifiable(_slots.keys.where(has));
  bool has(String id) => source(id) != null;
  S? source(String id) {
    final slot = _slots[id];
    return slot == null ? null : _states[slot];
  }

  double get maxStroke => renderer.maxStroke;

  List<S> sources(double minX, double minY, double maxX, double maxY) {
    final result = <String, S>{};
    for (final slot in renderer.candidates(minX, minY, maxX, maxY)) {
      final state = _states[slot];
      if (state != null) result[state.id] = state;
    }
    // The index still describes the previous geometry until the next flush.
    result.addAll(_pending);
    return result.values.toList();
  }

  void visitSources(void Function(S) action) =>
      _states.whereType<S>().forEach(action);

  Future<String> setShapes(List<S> states) async {
    final lastById = {for (final state in states) state.id: state};
    final order = lastById.values.indexed
        .map(
            (item) => (position: item.$1, state: item.$2, z: zIndexOf(item.$2)))
        .toList();
    order.sort((a, b) {
      final byZ = a.z.compareTo(b.z);
      return byZ == 0 ? a.position.compareTo(b.position) : byZ;
    });
    if (order.isNotEmpty &&
        _registered &&
        canReuse != null &&
        _reuse([
          for (final item in order) item.state
        ], [
          for (final item in order) item.z
        ], [
          for (final item in order) snapshotOf?.call(item.state)
        ])) return template();
    final next = <S>[];
    final snapshots = <Object?>[];
    final z = <int>[];
    final geometry = <T?>[];
    final slots = <String, int>{};
    for (final item in order) {
      final accepts = canTile;
      if (accepts != null) {
        if (!accepts(item.state)) continue;
      } else {
        final tile = toTile(item.state);
        if (tile == null) continue;
        geometry.add(tile);
      }
      slots[item.state.id] = next.length;
      next.add(item.state);
      if (canReuse != null) z.add(item.z);
      if (snapshotOf != null) snapshots.add(snapshotOf!(item.state));
    }
    final storage = createStorage?.call(next);
    if (storage != null) {
      renderer.setStorage(storage);
    } else {
      renderer.replace(canTile == null ? geometry : next.map(toTile).toList());
    }
    _cancelPending();
    _states = List<S?>.of(next);
    _sourceZ = z;
    _snapshots = snapshots;
    _slots
      ..clear()
      ..addAll(slots);
    if (!_registered) {
      server.register(routeId, renderer);
      _registered = true;
    }
    _version++;
    return template();
  }

  void update(S state) {
    final slot = _slots[state.id];
    if (slot == null || _states[slot] == null) return;
    if (snapshotOf != null) _snapshots[slot] = null;
    _states[slot] = state;
    _pending[state.id] = state;
    _flushTimer ??= Timer(UPDATE_COALESCE, () => unawaited(flush()));
  }

  void remove(String id) {
    final slot = _slots[id];
    if (slot == null) return;
    renderer.update([(slot, null)]);
    _slots.remove(id);
    _states[slot] = null;
    if (snapshotOf != null) _snapshots[slot] = null;
    _pending.remove(id);
    _removedSinceFlush = true;
    _flushTimer ??= Timer(UPDATE_COALESCE, () => unawaited(flush()));
  }

  bool _removedSinceFlush = false;

  Future<void> flush() async {
    _flushTimer?.cancel();
    _flushTimer = null;
    if (!_registered || (_pending.isEmpty && !_removedSinceFlush)) return;
    final changes = <(int, T?)>[];
    for (final state in _pending.values) {
      final slot = _slots[state.id];
      if (slot != null) changes.add((slot, toTile(state)));
    }
    renderer.update(changes);
    _pending.clear();
    _removedSinceFlush = false;
    _version++;
    await onTemplateChanged?.call(template());
  }

  String template() =>
      server.urlTemplate(routeId, tileSize, cacheKey: _version.toString());

  void _cancelPending() {
    _flushTimer?.cancel();
    _flushTimer = null;
    _pending.clear();
    _removedSinceFlush = false;
  }

  void dispose() {
    _cancelPending();
    if (_registered) server.unregister(routeId);
    _registered = false;
    _slots.clear();
    _states = [];
    _sourceZ = [];
    _snapshots = [];
    renderer.clear();
  }
}
