import '../controller/native_overlay_controller.dart';
import '../mutex.dart';
import '../overlay_collector.dart';

abstract interface class ShapeTilingSupport<S extends ComponentState> {
  Future<Set<String>> route(List<S> data);
  List<S> tiledStates();
  bool isTiled(String id);
  void update(S state);
  Future<void> reorder(S state);
  void remove(String id);
  Future<void> clear();
  void dispose();
}

/// Coordinates admission to a tile route with admission to the native renderer.
mixin TiledShapeOverlayController<S extends ComponentState, E extends Object, A>
    on NativeOverlayController<S, E, A> {
  final _routing = Mutex();
  final _tiledZ = <String, int>{};
  ShapeTilingSupport<S>? _activeTiler;
  bool _routingDisposed = false;
  bool _sharedTiles = false;
  bool shareTiledSource(ShapeTilingSupport<S>? source) => false;
  bool hasNativeDrawing(E entity) => true;

  ShapeTilingSupport<S>? get shapeTiler;
  E createTiledEntity(S state);
  bool canTileShape(S state);
  int zIndexOfShape(S state);

  @override
  bool isNativeEntity(E entity) => !_tiledZ.containsKey(stateOf(entity).id);

  @override
  Future<void> add(List<S> data) {
    final requested = List<S>.of(data);
    return _routing.withLock(() async {
      if (_routingDisposed) return;
      final tiler = shapeTiler;
      final previous = _activeTiler;
      if (previous != null && !identical(previous, tiler)) {
        await previous.clear();
        if (_routingDisposed) return;
      }
      _activeTiler = tiler;
      final ids = await tiler?.route(requested) ?? const <String>{};
      if (_routingDisposed) return;
      _sharedTiles = shareTiledSource(tiler);
      for (final id in _tiledZ.keys.toList()) {
        if (!ids.contains(id)) {
          _tiledZ.remove(id);
          removeEntity(id);
        }
      }
      await super
          .add(requested.where((state) => !ids.contains(state.id)).toList());
      if (_routingDisposed) return;
      for (final state in tiler?.tiledStates() ?? <S>[]) {
        _tiledZ[state.id] = zIndexOfShape(state);
        if (!_sharedTiles) registerEntity(createTiledEntity(state));
      }
    });
  }

  @override
  Future<void> update(S state) => _routing.withLock(() async {
        if (_routingDisposed) return;
        final previousZ = _tiledZ[state.id];
        if (previousZ == null) {
          await super.update(state);
          return;
        }
        final tiler = _activeTiler!;
        if (canTileShape(state)) {
          final currentZ = zIndexOfShape(state);
          if (currentZ == previousZ) {
            tiler.update(state);
          } else {
            await tiler.reorder(state);
            if (_routingDisposed) return;
            _tiledZ[state.id] = currentZ;
          }
          if (!_sharedTiles) registerEntity(createTiledEntity(state));
          return;
        }
        final previous = getEntity(state.id);
        await withRendererLock(() => putNative(state));
        final current = getEntity(state.id);
        if (_routingDisposed ||
            current == null ||
            !hasNativeDrawing(current) ||
            identical(current, previous)) return;
        tiler.remove(state.id);
        _tiledZ.remove(state.id);
      });

  @override
  Future<void> clear() => _routing.withLock(() async {
        if (_routingDisposed) return;
        await _activeTiler?.clear();
        if (_routingDisposed) return;
        await super.clear();
        _tiledZ.clear();
      });

  @override
  void destroy() {
    _routingDisposed = true;
    _activeTiler?.dispose();
    final tiler = shapeTiler;
    if (!identical(tiler, _activeTiler)) tiler?.dispose();
    _activeTiler = null;
    _tiledZ.clear();
    super.destroy();
  }
}
