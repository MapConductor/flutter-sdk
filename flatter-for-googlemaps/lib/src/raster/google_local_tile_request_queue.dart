import 'dart:async';
import 'dart:typed_data';

class _Job {
  _Job(this.zoom);
  final int zoom;
  bool cancelled = false;
  final started = Completer<bool>();

  /// Cancels the job; a waiting job learns it at once.
  bool cancel() {
    if (cancelled) return false;
    cancelled = true;
    if (!started.isCompleted) started.complete(false);
    return true;
  }
}

/// android-sdk の `GoogleLocalTileRequestQueue`. Bounds local renders and
/// discards obsolete zooms before they occupy a worker.
///
/// Android blocks one SDK thread per tile; the plugin asks Dart for tiles
/// asynchronously, so a job waits on a future instead of a lock condition.
class GoogleLocalTileRequestQueue {
  GoogleLocalTileRequestQueue(this._render, {this.width = 4})
    : assert(width > 0);

  final int width;
  final Future<Uint8List?> Function(String url, bool Function() cancelled)
  _render;
  final _pending = <_Job>[];
  final _active = <_Job>{};
  bool _retryAfterZoom = false;
  double? _zoom;
  bool _closed = false;

  void updateZoom(double next) {
    if (!next.isFinite) return;
    _zoom = next;
    for (final job in [..._pending, ..._active]) {
      if ((job.zoom - next).abs() > 1.5 && job.cancel()) _retryAfterZoom = true;
    }
    _pending.removeWhere((job) => job.cancelled);
    _pump();
  }

  bool consumeRetryAfterZoom() {
    final retry = _retryAfterZoom;
    _retryAfterZoom = false;
    return retry;
  }

  void close() {
    _closed = true;
    for (final job in [..._pending, ..._active]) {
      job.cancel();
    }
    _pending.clear();
  }

  Future<Uint8List?> renderTile(String url, int tileZoom) async {
    final zoom = _zoom;
    if (_closed || (zoom != null && (tileZoom - zoom).abs() > 1.5)) {
      return null;
    }
    final job = _Job(tileZoom);
    _pending.add(job);
    _pump();
    if (!await job.started.future) return null;
    try {
      final bytes = await _render(url, () => job.cancelled);
      return job.cancelled ? null : bytes;
    } catch (_) {
      return null;
    } finally {
      _active.remove(job);
      _pump();
    }
  }

  void _pump() {
    _pending.removeWhere((job) => job.cancelled);
    while (_active.length < width && _pending.isNotEmpty) {
      final next = _closest();
      _pending.remove(next);
      _active.add(next);
      next.started.complete(true);
    }
    final current = _zoom;
    if (current == null || _pending.isEmpty) return;
    // Every slot is taken: a running job further from the current zoom than
    // the closest waiting one gives its slot up.
    final closest = (_closest().zoom - current).abs();
    for (final running in _active) {
      if ((running.zoom - current).abs() > closest + 0.25 && running.cancel()) {
        _retryAfterZoom = true;
      }
    }
  }

  _Job _closest() {
    final current = _zoom;
    var best = _pending.first;
    if (current == null) return best;
    for (final job in _pending) {
      if ((job.zoom - current).abs() < (best.zoom - current).abs()) best = job;
    }
    return best;
  }
}
