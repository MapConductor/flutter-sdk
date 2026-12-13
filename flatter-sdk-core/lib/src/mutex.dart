import 'dart:async';

/// Serializes asynchronous work within an isolate in arrival order.
class Mutex {
  Future<void> _tail = Future<void>.value();

  Future<T> withLock<T>(FutureOr<T> Function() work) async {
    final previous = _tail;
    final release = Completer<void>();
    _tail = release.future;
    await previous;
    try {
      return await work();
    } finally {
      release.complete();
    }
  }
}
