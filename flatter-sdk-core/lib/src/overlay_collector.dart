import 'dart:async';

import 'overlay_state_maps.dart';
import 'state_flow_delegate.dart';
import 'state_mutation_signal.dart';

abstract interface class ComponentState {
  String get id;
  StateMutationSignal get mutations;
}

typedef OverlayUpdateHandler<T> = FutureOr<void> Function(T state);

abstract interface class OverlayCollectorInterface<T extends ComponentState> {
  OverlayStateFlow<T> get flow;
  Future<void> add(T state);
  void remove(String id);
  void setUpdateHandler(OverlayUpdateHandler<T>? handler);
  void replaceAll(List<T> states);
}

class OverlayStateFlow<T extends ComponentState> {
  OverlayStateFlow._(this._onChanged);

  final void Function(Map<String, T>) _onChanged;
  final _state = StateFlowDelegate<Map<String, T>>({});
  Map<String, T> get value => _state.value;
  set value(Map<String, T> value) {
    _onChanged(value);
    _state.value = value;
  }

  Stream<Map<String, T>> get stream => _state.stream;
}

/// Batches membership changes separately from writes to a published state.
class OverlayCollector<T extends ComponentState>
    implements OverlayCollectorInterface<T>, StateMutationListener {
  OverlayCollector({required this.updateDebounce});

  final Duration updateDebounce;
  static const _membershipDebounce = Duration(milliseconds: 5);

  @override
  late final flow = OverlayStateFlow<T>._(_listenToWrittenStates);
  final _pendingMembership = <String, T?>{};
  final _mutated = <String, T>{};
  Timer? _membershipTimer;
  Timer? _updateTimer;
  OverlayUpdateHandler<T>? _handler;
  bool _delivering = false;
  int _handlerGeneration = 0;
  bool _disposed = false;

  Iterable<T> _states(Map<String, T> states) =>
      states is OverlayStateList<T> ? states.states() : states.values;

  void _listenToWrittenStates(Map<String, T> next) {
    _checkOpen();
    // Keep the list fast path and avoid index construction during a bulk pass.
    final previous = _states(flow.value);
    for (final state in previous) {
      if (!identical(_pendingMembership[state.id], state)) {
        state.mutations.stopListening(this);
      }
    }
    for (final state in _states(next)) {
      if (_pendingMembership.containsKey(state.id) &&
          _pendingMembership[state.id] == null) {
        continue;
      }
      final pending = _pendingMembership.remove(state.id);
      if (pending != null && !identical(pending, state)) {
        pending.mutations.stopListening(this);
      }
      state.mutations.listenTo(this, state);
    }
  }

  @override
  Future<void> add(T state) async {
    _checkOpen();
    final previous = _pendingMembership[state.id] ?? flow.value[state.id];
    if (!identical(previous, state)) previous?.mutations.stopListening(this);
    _pendingMembership[state.id] = state;
    state.mutations.listenTo(this, state);
    _scheduleMembership();
  }

  @override
  void remove(String id) {
    _checkOpen();
    _pendingMembership[id]?.mutations.stopListening(this);
    flow.value[id]?.mutations.stopListening(this);
    _pendingMembership[id] = null;
    _scheduleMembership();
  }

  void _scheduleMembership() {
    _membershipTimer?.cancel();
    _membershipTimer = Timer(_membershipDebounce, () {
      final next = copyOverlayStates(flow.value);
      for (final entry in _pendingMembership.entries) {
        final state = entry.value;
        if (state == null) {
          next.remove(entry.key);
        } else {
          next[entry.key] = state;
        }
      }
      _pendingMembership.clear();
      flow.value = next;
    });
  }

  @override
  void replaceAll(List<T> states) {
    _checkOpen();
    _membershipTimer?.cancel();
    for (final state in _pendingMembership.values) {
      state?.mutations.stopListening(this);
    }
    _pendingMembership.clear();
    flow.value = {for (final state in states) state.id: state};
  }

  @override
  void onMutated(ComponentState state) {
    if (_handler == null) return;
    _mutated[state.id] = state as T;
    _scheduleUpdates();
  }

  void _scheduleUpdates() {
    if (_delivering || _updateTimer != null || _mutated.isEmpty) return;
    _updateTimer = Timer(updateDebounce, _deliverUpdates);
  }

  Future<void> _deliverUpdates() async {
    _updateTimer = null;
    final handler = _handler;
    if (handler == null) return;
    final batch = _mutated.values.toList();
    _mutated.clear();
    final generation = _handlerGeneration;
    _delivering = true;
    try {
      for (final state in batch) {
        if (generation != _handlerGeneration) break;
        if (identical(state.mutations.currentListener, this)) {
          await handler(state);
        }
      }
    } finally {
      _delivering = false;
      _scheduleUpdates();
    }
  }

  @override
  void setUpdateHandler(OverlayUpdateHandler<T>? handler) {
    _checkOpen();
    _handler = handler;
    _handlerGeneration++;
    _updateTimer?.cancel();
    _updateTimer = null;
    _mutated.clear();
  }

  void _checkOpen() {
    if (_disposed) throw StateError('OverlayCollector has been disposed');
  }

  Future<void> dispose() {
    if (_disposed) return Future.value();
    setUpdateHandler(null);
    _membershipTimer?.cancel();
    for (final state in [
      ..._states(flow.value),
      ..._pendingMembership.values.whereType<T>()
    ]) {
      state.mutations.stopListening(this);
    }
    _pendingMembership.clear();
    _disposed = true;
    return flow._state.close();
  }
}
