import 'package:flutter/foundation.dart' show ChangeNotifier;

import 'marker_animation_overlay.dart';

/// The marker animations running on one map, as the marker renderers start
/// them. android-sdk-core's `MapViewScope.markerAnimationFlow`, ios-sdk-core's
/// and js-sdk-core's `MarkerAnimationStore` (MapConductor/parity manifest).
///
/// The renderers are handed this as their [MarkerAnimationOverlayHost]
/// (`MapViewBinder.bindOverlays` does it); the widget layer's
/// `MarkerAnimationLayer` shows what it holds and listens for changes.
///
/// An animation leaves when its `onFinished` is called, by whoever shows it.
/// A new animation for a marker that is still animating finishes the old one
/// first, so its side effects (showing the native marker again) still happen.
class MarkerAnimationStore extends ChangeNotifier
    implements MarkerAnimationOverlayHost {
  final _entries = <String, MarkerAnimationOverlayEntry>{};

  /// The running animations, in the order they started.
  List<MarkerAnimationOverlayEntry> get entries =>
      List.unmodifiable(_entries.values);

  @override
  void start(MarkerAnimationOverlayEntry entry) {
    _entries[entry.id]?.onFinished();
    late final MarkerAnimationOverlayEntry running;
    running = MarkerAnimationOverlayEntry(
      id: entry.id,
      state: entry.state,
      icon: entry.icon,
      animation: entry.animation,
      durationMillis: entry.durationMillis,
      onFinished: () {
        if (_remove(running)) entry.onFinished();
      },
    );
    _entries[entry.id] = running;
    notifyListeners();
  }

  /// Takes the animation off without finishing it (the renderer replaced it
  /// or the marker left the map).
  @override
  void cancel(String id) {
    if (_entries.remove(id) != null) notifyListeners();
  }

  /// Finishes every running animation now (calling its `onFinished`).
  void finishAll() {
    for (final entry in List.of(_entries.values)) {
      entry.onFinished();
    }
  }

  /// Whether [entry] was still running: an entry finishes once.
  bool _remove(MarkerAnimationOverlayEntry entry) {
    if (!identical(_entries[entry.id], entry)) return false;
    _entries.remove(entry.id);
    notifyListeners();
    return true;
  }

  @override
  void dispose() {
    _entries.clear();
    super.dispose();
  }
}
