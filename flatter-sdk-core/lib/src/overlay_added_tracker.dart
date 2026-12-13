import 'dart:async';

import 'overlay_collector.dart';

typedef OverlayAddedHandler<T extends ComponentState> = void Function(T);

class OverlayAddedTracker<T extends ComponentState> {
  OverlayAddedTracker(this.onAddedOf, {this.onCallbackError});

  final OverlayAddedHandler<T>? Function(T) onAddedOf;
  final void Function(Object, StackTrace)? onCallbackError;
  Object? _controller;
  Set<String> _onMap = {};
  int _generation = 0;

  Future<void> synced(
    Object controller,
    Iterable<T> data,
    bool Function(T) isOnMap, {
    Set<String>? sourceIds,
  }) async {
    if (!identical(controller, _controller)) {
      _controller = controller;
      _onMap = {};
    }
    final generation = ++_generation;
    final next = <String>{};
    final added = <T>[];
    var checked = 0;
    for (final state in data) {
      if (++checked % 4096 == 0) {
        await Future<void>.delayed(Duration.zero);
        if (generation != _generation) return;
      }
      if (_onMap.contains(state.id)) {
        next.add(state.id);
      } else if (isOnMap(state) && next.add(state.id)) {
        if (OverlayAddedListeners.active || onAddedOf(state) != null) {
          added.add(state);
        }
      }
    }
    _onMap = sourceIds != null &&
            next.length == sourceIds.length &&
            sourceIds.containsAll(next)
        ? sourceIds
        : next;
    if (added.isEmpty) return;
    OverlayAddedListeners.notify(added, onError: onCallbackError);
    for (final state in added) {
      _invokeOverlayCallback(
          () => onAddedOf(state)?.call(state), onCallbackError);
    }
  }
}

abstract final class OverlayAddedListeners {
  static final _listeners = <void Function(List<ComponentState>)>[];

  static bool get active => _listeners.isNotEmpty;

  static void Function() add(void Function(List<ComponentState>) listener) {
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }

  static void notify(List<ComponentState> data,
      {void Function(Object, StackTrace)? onError}) {
    final states = List<ComponentState>.unmodifiable(data);
    for (final listener in _listeners.toList()) {
      _invokeOverlayCallback(() => listener(states), onError);
    }
  }
}

void _invokeOverlayCallback(
    void Function() callback, void Function(Object, StackTrace)? onError) {
  try {
    callback();
  } catch (error, stackTrace) {
    try {
      onError?.call(error, stackTrace);
    } catch (_) {
      // Callback error reporting must leave the batch deliverable.
    }
  }
}
