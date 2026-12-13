import 'dart:async';

/// Current value and a stream that replays it to each new listener.
class StateFlowDelegate<T> {
  StateFlowDelegate(this._value);
  final _changes = StreamController<T>.broadcast();
  T _value;
  T get value => _value;
  set value(T next) {
    if (_changes.isClosed) throw StateError('StateFlowDelegate is closed');
    if (_value == next) return;
    _value = next;
    _changes.add(next);
  }

  T getValue() => value;
  void setValue(T next) => value = next;
  StateFlowDelegate<T> asStateFlow() => this;
  Stream<T> get stream => Stream.multi((listener) {
        final subscription =
            _changes.stream.listen(listener.add, onDone: listener.close);
        listener.onCancel = subscription.cancel;
        listener.add(value);
      });
  Future<void> close() => _changes.close();
}
