import 'dart:async';

import '../mutex.dart';
import '../overlay_collector.dart';
import 'overlay_controller_interface.dart';
import 'overlay_renderer_interface.dart';

/// Reconciles provider-owned native handles with a declarative overlay list.
abstract class NativeOverlayController<S extends ComponentState,
    E extends Object, A> extends SlottedOverlayController<S, E> {
  final _mutex = Mutex();
  bool _destroyed = false;
  final _appliedFingerprints = <String, Object>{};

  Future<void> withRendererLock(FutureOr<void> Function() work) =>
      _mutex.withLock(() async {
        if (!_destroyed) await work();
      });

  /// Resolve local assets inside the renderer lock, before taking fingerprints.
  Future<void>? prepareOverlays(Iterable<S> states) => null;

  bool preserveOnComposition(E entity) => false;
  bool isNativeEntity(E entity) => true;

  E? _nativeEntity(String id) {
    final entity = getEntity(id);
    return entity == null || !isNativeEntity(entity) ? null : entity;
  }

  Object _appliedFingerprint(E entity) =>
      _appliedFingerprints[stateOf(entity).id] ?? fingerprintOfEntity(entity);

  void _forget(String id) {
    removeEntity(id);
    _appliedFingerprints.remove(id);
  }

  void _remember(E entity, Object fingerprint) {
    registerEntity(entity);
    _appliedFingerprints[stateOf(entity).id] = fingerprint;
  }

  Future<void> putNative(S state) async {
    final entity = _nativeEntity(state.id);
    if (entity == null) {
      await _add([OverlayAddParams(state: state)]);
    } else {
      if (fingerprintOfState(state) == _appliedFingerprint(entity)) return;
      await _change([
        OverlayRendererInterfaceChangeParamsInterface(
            current: createEntity(state, actualOf(entity)), prev: entity),
      ]);
    }
    if (!_destroyed) await nativeRenderer.onPostProcess();
  }

  Future<void> removeNative(String id) async {
    final entity = getEntity(id);
    if (entity == null) return;
    await nativeRenderer.onRemove([entity]);
    _forget(id);
    if (!_destroyed) await nativeRenderer.onPostProcess();
  }

  OverlayRendererInterface<A, S, E> get nativeRenderer;
  Iterable<E> allEntities();
  Iterable<E> nativeEntities() => allEntities().where(isNativeEntity);
  E? getEntity(String id);
  void registerEntity(E entity);
  void removeEntity(String id);
  void clearEntities();
  S stateOf(E entity);
  Object fingerprintOfState(S state);
  Object fingerprintOfEntity(E entity);
  A actualOf(E entity);
  Future<void> onEntityAdded(E entity) async {}
  Future<void> onEntityUpdated(E previous, E current) async {}
  E createEntity(S state, A actual);

  @override
  Future<void> add(List<S> data) {
    final requested = {for (final state in data) state.id: state};
    return _mutex.withLock(() async {
      if (_destroyed) return;
      final preparation = prepareOverlays(requested.values);
      if (preparation != null) await preparation;
      if (_destroyed) return;
      final removed = nativeEntities()
          .where((e) =>
              !requested.containsKey(stateOf(e).id) &&
              !preserveOnComposition(e))
          .toList();
      final added = <OverlayAddParams<S>>[];
      final updated = <OverlayRendererInterfaceChangeParamsInterface<E>>[];
      for (final state in requested.values) {
        final existing = _nativeEntity(state.id);
        if (existing == null) {
          added.add(OverlayAddParams(state: state));
        } else {
          final current = createEntity(state, actualOf(existing));
          if (fingerprintOfEntity(current) == _appliedFingerprint(existing)) {
            registerEntity(current);
          } else {
            updated.add(OverlayRendererInterfaceChangeParamsInterface(current: current, prev: existing));
          }
        }
      }
      if (removed.isNotEmpty) {
        await nativeRenderer.onRemove(removed);
        for (final entity in removed) {
          _forget(stateOf(entity).id);
        }
      }
      await _add(added);
      await _change(updated);
      if (!_destroyed) await nativeRenderer.onPostProcess();
    });
  }

  @override
  Future<void> update(S state) => _mutex.withLock(() async {
        if (_destroyed) return;
        final preparation = prepareOverlays([state]);
        if (preparation != null) await preparation;
        if (_destroyed) return;
        final existing = _nativeEntity(state.id);
        if (existing == null ||
            fingerprintOfState(state) == _appliedFingerprint(existing)) return;
        await _change([
          OverlayRendererInterfaceChangeParamsInterface(
            current: createEntity(state, actualOf(existing)),
            prev: existing,
          )
        ], animateUpdate: true);
        if (!_destroyed) await nativeRenderer.onPostProcess();
      });

  Future<void> _add(List<OverlayAddParams<S>> params) async {
    if (params.isEmpty || _destroyed) return;
    final fingerprints =
        params.map((param) => fingerprintOfState(param.state)).toList();
    final actual = await nativeRenderer.onAdd(params);
    _checkLength(actual.length, params.length);
    final created = <(E, Object)>[];
    for (var i = 0; i < params.length; i++) {
      final value = actual[i];
      if (value != null)
        created.add((createEntity(params[i].state, value), fingerprints[i]));
    }
    if (_destroyed) {
      if (created.isNotEmpty)
        await nativeRenderer.onRemove(created.map((item) => item.$1).toList());
    } else {
      for (final (entity, fingerprint) in created) {
        _remember(entity, fingerprint);
      }
      for (final (entity, _) in created) {
        if (_destroyed) return;
        await onEntityAdded(entity);
      }
    }
  }

  Future<void> _change(List<OverlayRendererInterfaceChangeParamsInterface<E>> params,
      {bool animateUpdate = false}) async {
    if (params.isEmpty || _destroyed) return;
    final fingerprints =
        params.map((param) => fingerprintOfEntity(param.current)).toList();
    final actual = await nativeRenderer.onChange(params);
    _checkLength(actual.length, params.length);
    final changed = <(E, E, Object)>[];
    for (var i = 0; i < params.length; i++) {
      final value = actual[i];
      if (value != null)
        changed.add((
          params[i].prev,
          createEntity(stateOf(params[i].current), value),
          fingerprints[i]
        ));
    }
    if (_destroyed) {
      if (changed.isNotEmpty)
        await nativeRenderer
            .onRemove(changed.map((change) => change.$2).toList());
    } else {
      for (final (previous, current, fingerprint) in changed) {
        if (_destroyed) return;
        _remember(current, fingerprint);
        if (animateUpdate) await onEntityUpdated(previous, current);
      }
    }
  }

  void _checkLength(int actual, int expected) {
    if (actual != expected) {
      throw StateError(
          'Renderer returned $actual handles for $expected requests');
    }
  }

  @override
  Future<void> clear() => _mutex.withLock(() async {
        if (_destroyed) return;
        await nativeRenderer.onRemove(nativeEntities().toList());
        clearEntities();
        _appliedFingerprints.clear();
        if (!_destroyed) await nativeRenderer.onPostProcess();
      });

  @override
  bool has(String id) => getEntity(id) != null;

  @override
  void destroy() {
    _destroyed = true;
    clearEntities();
    _appliedFingerprints.clear();
  }
}
