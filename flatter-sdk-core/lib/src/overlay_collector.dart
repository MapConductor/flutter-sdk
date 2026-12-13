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
    implements OverlayCollectorInterface<T> {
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

  /// The membership [_listenToWrittenStates] last listened to.
  Map<String, T> _published = const {};

  /// What this collector listens through, replaced at every
  /// [_listenToWrittenStates] pass. A state's listener says whether it
  /// reports here (a [_PassToken] of this collector) and whether this pass
  /// has seen it (the current one).
  late _PassToken _token = _PassToken(this);

  Iterable<T> _states(Map<String, T> states) =>
      states is OverlayStateList<T> ? states.states() : states.values;

  _PassToken? _tokenOf(T state) {
    final listener = state.mutations.currentListener;
    return listener is _PassToken && identical(listener.collector, this)
        ? listener
        : null;
  }

  void _stop(T state) {
    final token = _tokenOf(state);
    if (token != null) state.mutations.stopListening(token);
  }

  void _listen(T state) {
    state.mutations.listenTo(_token, state);
  }

  void _listenToWrittenStates(Map<String, T> states) {
    _checkOpen();
    final previous = _published;
    _published = states;
    final pass = _PassToken(this);
    _token = pass;
    final anyPending = _pendingMembership.isNotEmpty;
    for (final state in _states(states)) {
      final id = state.id;
      if (anyPending) {
        // A removal waiting for publication wins over this membership.
        if (_pendingMembership.containsKey(id) &&
            _pendingMembership[id] == null) {
          continue;
        }
        final pending = _pendingMembership.remove(id);
        if (pending != null && !identical(pending, state)) _stop(pending);
      }
      // Already reporting here: whatever held its id before was stopped
      // when it started. Most of a bulk list is, from the last pass.
      if (_tokenOf(state) == null) {
        final old = previous[id];
        if (old != null && !identical(old, state)) _stop(old);
      }
      state.mutations.listenTo(pass, state);
    }
    // What the last pass listened to and this one did not see has left.
    // Only stop what this path started: a state added through [add] may not
    // have reached [flow] yet (membership is debounced).
    final stillPending = _pendingMembership.isNotEmpty;
    for (final state in _states(previous)) {
      final heard = _tokenOf(state);
      if (heard != null &&
          !identical(heard, pass) &&
          (!stillPending || !identical(_pendingMembership[state.id], state))) {
        state.mutations.stopListening(heard);
      }
    }
  }

  @override
  Future<void> add(T state) async {
    _checkOpen();
    final previous = _pendingMembership[state.id] ?? _published[state.id];
    _pendingMembership[state.id] = state;
    if (previous != null && !identical(previous, state)) _stop(previous);
    _listen(state);
    _scheduleMembership();
  }

  @override
  void remove(String id) {
    _checkOpen();
    final pending = _pendingMembership[id];
    if (pending != null) _stop(pending);
    final published = _published[id];
    if (published != null) _stop(published);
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
    final next = <String, T>{for (final state in states) state.id: state};
    for (final map in [_published, flow.value, _pendingMembership]) {
      for (final entry in map.entries) {
        final state = entry.value;
        if (state != null && !identical(next[entry.key], state)) _stop(state);
      }
    }
    _pendingMembership.clear();
    flow.value = next;
  }

  /// A write to a state this collector listens to. Delivered only while the
  /// state is still a member (published, or added and waiting to be): a
  /// state left listening by a membership change this collector never saw
  /// is dropped here.
  void _onMutated(ComponentState state, _PassToken via) {
    if (_handler == null) return;
    final id = state.id;
    // Heard through the latest pass's token: the latest published membership
    // has it. Otherwise look it up (pending adds, a newer flow value).
    if (!identical(via, _token) &&
        !identical(_pendingMembership[id], state) &&
        !identical(flow.value[id], state) &&
        !identical(_published[id], state)) {
      return;
    }
    _mutated[id] = state as T;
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
        if (_tokenOf(state) != null) {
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
      ..._states(_published),
      ..._states(flow.value),
      ..._pendingMembership.values.whereType<T>()
    ]) {
      _stop(state);
    }
    _pendingMembership.clear();
    _disposed = true;
    return flow._state.close();
  }
}

class _PassToken implements StateMutationListener {
  _PassToken(this.collector);

  final OverlayCollector<ComponentState> collector;

  @override
  void onMutated(ComponentState state) => collector._onMutated(state, this);
}
