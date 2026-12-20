import 'overlay_collector.dart';

abstract interface class StateMutationListener {
  void onMutated(ComponentState state);
}

/// Reports changes to the collector that currently owns a state.
class StateMutationSignal {
  Object? _listener;
  ComponentState? _source;

  Object? get currentListener => _listener;

  void listen(void Function()? listener) {
    _source = null;
    _listener = listener;
  }

  void listenTo(StateMutationListener listener, ComponentState state) {
    _source = state;
    _listener = listener;
  }

  void stopListening(StateMutationListener listener) {
    if (identical(_listener, listener)) listen(null);
  }

  /// Writes made inside [silently] are not reported.
  bool _muted = false;

  /// Runs [block] without reporting its writes. For a caller that hands the
  /// written states over itself right after (`OwnedOverlays`, copying a
  /// list's values into the objects already on the map): the renderer then
  /// compares each state with what it drew, instead of hearing each write.
  R silently<R>(R Function() block) {
    _muted = true;
    try {
      return block();
    } finally {
      _muted = false;
    }
  }

  void notifyMutated() {
    if (_muted) return;
    final listener = _listener;
    if (listener is StateMutationListener) {
      listener.onMutated(_source!);
    } else if (listener is void Function()) {
      listener();
    }
  }

  /// A [MutableState] holding [initial] that reports its writes to this
  /// signal. An assignment equal to the current value is dropped.
  MutableState<T> notifying<T>(T initial) => _NotifyingState(initial, this);
}

/// A readable and writable value holder, the Dart counterpart of Compose's
/// `MutableState`.
abstract interface class MutableState<T> {
  T get value;
  set value(T value);

  T component1();

  void Function(T) component2();
}

/// Writes through and reports the write. Only a real change is reported.
class _NotifyingState<T> implements MutableState<T> {
  _NotifyingState(this._value, this._signal);

  T _value;
  final StateMutationSignal _signal;

  @override
  T get value => _value;
  @override
  set value(T value) {
    if (_value == value) return;
    _value = value;
    _signal.notifyMutated();
  }

  @override
  T component1() => value;

  @override
  void Function(T) component2() => (it) => value = it;
}
