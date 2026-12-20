import 'dart:async';
import 'dart:developer' as developer;

import 'overlay_collector.dart';

typedef OverlayAddedHandler<T extends ComponentState> = void Function(T);

class OverlayAddedTracker<T extends ComponentState> {
  OverlayAddedTracker(this.onAddedOf);

  final OverlayAddedHandler<T>? Function(T) onAddedOf;
  Object? _controller;
  Set<String> _onMap = {};
  int _generation = 0;

  static const checksPerYield = 4096;

  /// [data] has just been handed to [controller]. Calls `onAdded` on the
  /// states [isOnMap] now reports that were not on the map before.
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
    final previous = _onMap;
    // A completed bulk composition can share its immutable generation's
    // source-map keys. Allocate a new ID set only for partial admission.
    final next = sourceIds == null ? <String>{} : null;
    Set<String>? missing;
    List<T>? added;
    var checked = 0;
    final listening = OverlayAddedListeners.active;
    for (final state in data) {
      if (++checked % checksPerYield == 0) {
        await Future<void>.delayed(Duration.zero);
        // The composition moved on: nothing is recorded or called.
        if (generation != _generation) return;
      }
      final id = state.id;
      if (previous.contains(id)) {
        next?.add(id);
      } else if (isOnMap(state)) {
        next?.add(id);
        if (listening || onAddedOf(state) != null) {
          (added ??= <T>[]).add(state);
        }
      } else if (sourceIds != null) {
        (missing ??= <String>{}).add(id);
      }
    }
    // Recorded and called without suspending, so a cancellation cannot
    // leave some of them called and the rest forgotten.
    final missingIds = missing;
    _onMap = next ??
        (missingIds == null
            ? sourceIds!
            : sourceIds!.where((id) => !missingIds.contains(id)).toSet());
    if (added != null) notifyOverlaysAdded(added, onAddedOf);
  }
}

/// Tells [OverlayAddedListeners] that [states] are on the map, then calls
/// each one's `onAdded` ([onAddedOf]). For controllers, not for apps.
void notifyOverlaysAdded<T extends ComponentState>(
  List<T> states,
  OverlayAddedHandler<T>? Function(T) onAddedOf,
) {
  OverlayAddedListeners.notify(states);
  for (final state in states) {
    final callback = onAddedOf(state);
    if (callback == null) continue;
    try {
      callback(state);
    } catch (e, stack) {
      // One app callback that throws must not keep the others from running.
      _logError('onAdded of ${state.id} threw', e, stack);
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

  static void notify(List<ComponentState> states) {
    for (final listener in _listeners.toList()) {
      try {
        listener(states);
      } catch (e, stack) {
        _logError('an overlay-added listener threw', e, stack);
      }
    }
  }
}

void _logError(String message, Object error, StackTrace stack) {
  try {
    developer.log(message,
        name: 'MapConductor', level: 1000, error: error, stackTrace: stack);
  } catch (_) {
    // Logging must leave the batch deliverable.
  }
}
