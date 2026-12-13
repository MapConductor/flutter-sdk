import 'dart:async';

class TileActivity {
  int _count = 0;
  final _listeners = <void Function(bool)>{};

  bool get active => _count > 0;

  void begin() {
    if (++_count == 1) _emit(true);
  }

  void end() {
    if (_count > 0 && --_count == 0) _emit(false);
  }

  Future<R> during<R>(FutureOr<R> Function() block) async {
    try {
      begin();
      return await block();
    } finally {
      end();
    }
  }

  void Function() subscribe(void Function(bool) listener) {
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }

  void _emit(bool active) {
    for (final listener in _listeners.toList()) {
      listener(active);
    }
  }
}
