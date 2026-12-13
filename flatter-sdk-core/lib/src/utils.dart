import 'dart:async';

extension DebounceBatch<T> on Stream<T> {
  Stream<List<T>> debounceBatch(
      {required Duration window, required int maxSize}) {
    if (maxSize <= 0) throw ArgumentError.value(maxSize, 'maxSize');
    late StreamController<List<T>> result;
    StreamSubscription<T>? subscription;
    Timer? timer;
    var batch = <T>[];
    void flush() {
      timer?.cancel();
      timer = null;
      if (batch.isEmpty) return;
      final current = batch;
      batch = <T>[];
      result.add(current);
    }

    result = StreamController<List<T>>(
        onListen: () {
          subscription = listen((item) {
            batch.add(item);
            timer?.cancel();
            if (batch.length >= maxSize) {
              flush();
            } else {
              timer = Timer(window, flush);
            }
          }, onError: (Object e, StackTrace stack) {
            flush();
            result.addError(e, stack);
          }, onDone: () {
            flush();
            result.close();
          });
        },
        onPause: () => subscription?.pause(),
        onResume: () => subscription?.resume(),
        onCancel: () async {
          timer?.cancel();
          batch.clear();
          await subscription?.cancel();
        });
    return result.stream;
  }
}
