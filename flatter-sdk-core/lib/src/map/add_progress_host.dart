import '../add_progress.dart';
import '../controller/base_map_view_controller.dart';
import '../controller/overlay_kind.dart';
import '../controller/overlay_tile_activity.dart';
import '../internal_map_conductor_api.dart';
import '../overlay_added_tracker.dart';
import '../overlay_collector.dart';

/// The onAddStart / onAddProgress / onAddEnd a bulk declaration was given:
/// `scope.markers(states, onAddStart: ...)`, android's
/// `Markers(states, onAddStart = ...)`. See [AddProgressTracker] for when
/// each is called.
class AddProgressCallbacks {
  const AddProgressCallbacks({
    this.onAddStart,
    this.onAddProgress,
    this.onAddEnd,
  });

  final void Function(int total)? onAddStart;
  final void Function(int added, int total)? onAddProgress;
  final void Function(int total)? onAddEnd;

  /// Whether any of the three is set: a declaration without them is not
  /// tracked.
  bool get wanted =>
      onAddStart != null || onAddProgress != null || onAddEnd != null;
}

/// One bulk declaration with [AddProgressCallbacks], in one run of
/// `content`: ios-sdk-core's `AddProgressRequest`.
@InternalMapConductorApi()
class AddProgressRequest {
  const AddProgressRequest({
    required this.kind,
    required this.states,
    required this.callbacks,
    this.key,
  });

  final OverlayKind kind;

  /// The declared list. [MapViewBinder] replaces each state with the object
  /// that owns its id on the map before [AddProgressHost.sync].
  final List<ComponentState> states;
  final AddProgressCallbacks callbacks;

  /// Tells the collection apart from the others of its kind; without it, the
  /// n-th of its kind in a run is the n-th of the previous run.
  final Object? key;
}

/// The [AddProgressTracker]s of one map's bulk declarations, kept across
/// runs of `content`: ios-sdk-core's `AddProgressHost`. On android each
/// collection composable keeps its own (`rememberAddProgress`); Flutter's
/// `content` is a function run on every rebuild, so [MapViewBinder] hands
/// this the declarations of each run.
///
/// A collection starts from nothing when it leaves `content` and comes back.
/// A run that hands it the same objects as the last one, with no values
/// copied into them, is not a hand-over: a rebuild calls nothing.
@InternalMapConductorApi()
class AddProgressHost {
  AddProgressHost({int Function()? now, AddProgressTimerFactory? timer})
    : _now = now,
      _timer = timer;

  final int Function()? _now;
  final AddProgressTimerFactory? _timer;
  final _collections = <Object, _Collection>{};
  void Function()? _removeListener;
  BaseMapViewController? _controller;

  /// The collections tracked now (for tests).
  int get size => _collections.length;

  /// The declarations of one run, their states being the objects about to be
  /// handed to the collectors; [copied] are the ids whose values this run
  /// copied into objects already on the map. Call before the hand-over, so
  /// that no arrival comes ahead of it.
  void sync(
    List<AddProgressRequest> requests, {
    Set<String> copied = const {},
  }) {
    if (requests.isEmpty && _collections.isEmpty) return;
    final counts = <OverlayKind, int>{};
    final live = <Object>{};
    for (final request in requests) {
      final n = counts[request.kind] ?? 0;
      counts[request.kind] = n + 1;
      final key = (request.kind, request.key ?? n);
      if (!live.add(key)) {
        throw StateError('Duplicate add progress key: ${request.key}');
      }
      final collection = _collections[key] ??= _open(request.kind);
      collection.sync(request, copied);
    }
    for (final key in _collections.keys.toList()) {
      if (live.contains(key)) continue;
      _collections.remove(key)!.dispose();
    }
    if (_collections.isEmpty) {
      _removeListener?.call();
      _removeListener = null;
    } else {
      _removeListener ??= OverlayAddedListeners.add((states) {
        for (final collection in _collections.values.toList()) {
          collection.tracker.arrived(states);
        }
      });
    }
  }

  /// [controller] draws the overlays now: its tilers' activity counts as
  /// work. Until [unbind].
  void bind(BaseMapViewController controller) {
    _controller = controller;
    for (final collection in _collections.values) {
      collection.observe(controller);
    }
  }

  void unbind() {
    _controller = null;
    for (final collection in _collections.values) {
      collection.observe(null);
    }
  }

  void dispose() {
    _removeListener?.call();
    _removeListener = null;
    for (final collection in _collections.values) {
      collection.dispose();
    }
    _collections.clear();
    _controller = null;
  }

  _Collection _open(OverlayKind kind) {
    final collection = _Collection(
      kind,
      AddProgressTracker(now: _now, timer: _timer),
    );
    final controller = _controller;
    if (controller != null) collection.observe(controller);
    return collection;
  }
}

class _Collection {
  _Collection(this.kind, this.tracker);

  final OverlayKind kind;
  final AddProgressTracker tracker;
  List<ComponentState>? _last;
  Set<String> _ids = const {};
  final _stops = <void Function()>[];

  void sync(AddProgressRequest request, Set<String> copied) {
    final callbacks = request.callbacks;
    tracker
      ..onAddStart = callbacks.onAddStart
      ..onAddProgress = callbacks.onAddProgress
      ..onAddEnd = callbacks.onAddEnd;
    final states = request.states;
    final last = _last;
    if (last != null &&
        _sameObjects(last, states) &&
        (copied.isEmpty || !states.any((s) => copied.contains(s.id)))) {
      return;
    }
    _last = states;
    final ids = {for (final state in states) state.id};
    final added = tracker.newStates(states, _ids, wanted: true);
    _ids = ids;
    tracker.track(states, ids, added);
  }

  /// Follows the busy state of [controller]'s tilers of this kind; none
  /// stops following.
  void observe(BaseMapViewController? controller) {
    for (final stop in _stops) {
      stop();
    }
    _stops.clear();
    final activity = controller?.overlayTileActivity(kind) ?? const [];
    void changed(bool _) =>
        tracker.drawingChanged(activity.any((it) => it.active));
    for (final it in activity) {
      _stops.add(it.subscribe(changed));
    }
    changed(false);
  }

  void dispose() {
    for (final stop in _stops) {
      stop();
    }
    _stops.clear();
    tracker.dispose();
  }

  static bool _sameObjects(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }
}
