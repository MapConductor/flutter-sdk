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

  void notifyMutated() {
    final listener = _listener;
    if (listener is StateMutationListener) {
      listener.onMutated(_source!);
    } else if (listener is void Function()) {
      listener();
    }
  }

  NotifyingState<T> notifying<T>(T initial) => NotifyingState._(initial, this);
}

class NotifyingState<T> {
  NotifyingState._(this._value, this._signal);

  T _value;
  final StateMutationSignal _signal;

  T get value => _value;
  set value(T value) {
    if (_value == value) return;
    _value = value;
    _signal.notifyMutated();
  }
}
