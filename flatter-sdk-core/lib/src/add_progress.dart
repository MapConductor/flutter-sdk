// The same name as android-sdk-core's AddProgress.kt, ios-sdk-core's
// AddProgress.swift and js-sdk-core's AddProgress.ts.
import 'dart:async';

import 'overlay_collector.dart';

typedef AddProgressTimerFactory = Timer Function(
    Duration delay, void Function() callback);

final _uptime = Stopwatch()..start();
int _uptimeMillis() => _uptime.elapsedMilliseconds;

/// How far a collection (`markers`, `circles`, `polylines`, `polygons`) is
/// with putting its states on the map: for a list of thousands the screen
/// shows nothing until they are drawn, and these say that work is going on.
///
/// "On the map" is what each state's `onAdded` means: drawn natively, or, for
/// a state drawn in tiles, its tiles handed to the map. The work does not end
/// there for tiles, so the collection also counts as busy while its tiles are
/// being drawn ([drawingChanged]).
///
/// - `onAddStart(total)`: a list was handed over, or tiles have been drawn
///   for [drawStartDelayMs] without one; `total` is how many states the list
///   brought that are not on the map yet (0 when it only removed or updated
///   states, or for tiles alone).
/// - `onAddProgress(added, total)`: how many of them are on the map so far,
///   at most every 100 ms, and once more with `added == total` before the end
///   when `total` is not 0.
/// - `onAddEnd(total)`: all of them are on the map and nothing has been drawn
///   for [settleMs]. A state taken out of the list before it got there no
///   longer counts against the end.
///
/// A list that brings new states while an earlier one is still being added
/// starts over: a new `onAddStart` with only the new states, and no
/// `onAddEnd` for the earlier list.
///
/// The host calls [track] before each hand-over, passes [arrived] the states
/// of `OverlayAddedListeners` and [drawingChanged] the busy state of the
/// controller's overlay tile activity. The shared cases are
/// MapConductor/parity `vectors/add-progress.json`.
class AddProgressTracker {
  AddProgressTracker({
    int Function()? now,
    AddProgressTimerFactory? timer,
  })  : _now = now ?? _uptimeMillis,
        _timer = timer ?? Timer.new;

  static const progressIntervalMs = 100;

  /// Drawing alone counts as work only once it has lasted this long: a camera
  /// move over cached tiles does not.
  static const drawStartDelayMs = 200;

  /// Quiet this long -- nothing handed over, arriving or drawn -- before
  /// onAddEnd.
  static const settleMs = 400;

  final int Function() _now;
  final AddProgressTimerFactory _timer;

  void Function(int total)? onAddStart;
  void Function(int added, int total)? onAddProgress;
  void Function(int total)? onAddEnd;

  /// State objects handed over and not on the map yet, by id.
  Map<String, ComponentState> _pending = {};
  int _total = 0;
  int _added = 0;
  // Far enough in the past that the first progress is never held back.
  static const _longAgo = -(1 << 50);
  int _lastProgressAt = _longAgo;
  Timer? _progressTimer;

  /// Between an onAddStart and its onAddEnd.
  bool _started = false;

  /// The last list had states: an empty list after an empty one hands
  /// nothing over.
  bool _hadStates = false;

  /// The collection's tiles are being drawn.
  bool _drawing = false;

  /// When the last reason to be busy ended.
  int _quietSince = _longAgo;
  Timer? _settle;
  Timer? _drawStart;

  /// The states of [states] whose id is not in [prevIds], or none when no
  /// one listens.
  List<T> newStates<T extends ComponentState>(
    List<T> states,
    Set<String> prevIds, {
    required bool wanted,
  }) =>
      wanted
          ? [
              for (final state in states)
                if (!prevIds.contains(state.id)) state,
            ]
          : const [];

  /// [states] (ids [nextIds]) is about to be handed to the collector and
  /// [newStates] are the ones it adds. Call before the hand-over, so that no
  /// arrival comes ahead of it.
  void track(
    List<ComponentState> states,
    Set<String> nextIds,
    List<ComponentState> newStates,
  ) {
    final hadStates = _hadStates;
    _hadStates = states.isNotEmpty;
    if (states.isEmpty && !hadStates) return;
    if (_pending.isNotEmpty) {
      final before = _pending.length;
      _pending.removeWhere((id, _) => !nextIds.contains(id));
      _total -= before - _pending.length;
      // A state that is still coming may be handed over as a new object with
      // the same id; the map reports that object.
      if (_pending.isNotEmpty && newStates.isEmpty) {
        for (final state in states) {
          if (_pending.containsKey(state.id)) _pending[state.id] = state;
        }
      }
    }
    _quietSince = _now();
    if (newStates.isNotEmpty) {
      _progressTimer?.cancel();
      _progressTimer = null;
      _pending = {for (final s in newStates) s.id: s};
      _total = newStates.length;
      _added = 0;
      _lastProgressAt = _longAgo;
      _begin(_total);
    } else if (!_started) {
      _total = 0;
      _added = 0;
      _begin(0);
    }
    _scheduleSettle();
  }

  /// States reached the map (any collection's, any map's: only ours count).
  void arrived(List<ComponentState> states) {
    if (_pending.isEmpty) return;
    var hit = false;
    for (final state in states) {
      if (identical(_pending[state.id], state)) {
        _pending.remove(state.id);
        _added++;
        hit = true;
      }
    }
    if (!hit) return;
    if (_pending.isEmpty) {
      // A map keeps its table at the largest size it reached.
      _pending = {};
      _quietSince = _now();
      _scheduleSettle();
    } else {
      _reportProgress();
    }
  }

  /// Whether the collection's tiles are being drawn now.
  void drawingChanged(bool drawing) {
    if (drawing == _drawing) return;
    _drawing = drawing;
    if (drawing) {
      _settle?.cancel();
      _settle = null;
      if (!_started && _drawStart == null) {
        _drawStart = _timer(const Duration(milliseconds: drawStartDelayMs), () {
          _drawStart = null;
          if (_drawing && !_started) {
            _total = 0;
            _added = 0;
            _begin(0);
          }
        });
      }
    } else {
      _drawStart?.cancel();
      _drawStart = null;
      _quietSince = _now();
      _scheduleSettle();
    }
  }

  void dispose() {
    _progressTimer?.cancel();
    _progressTimer = null;
    _settle?.cancel();
    _settle = null;
    _drawStart?.cancel();
    _drawStart = null;
    _pending = {};
  }

  void _begin(int total) {
    _started = true;
    _drawStart?.cancel();
    _drawStart = null;
    onAddStart?.call(total);
  }

  void _scheduleSettle() {
    if (!_started) return;
    _settle?.cancel();
    _settle = _timer(const Duration(milliseconds: settleMs), () {
      _settle = null;
      _finishIfIdle();
    });
  }

  void _finishIfIdle() {
    if (!_started || _drawing || _pending.isNotEmpty) return;
    final wait = _quietSince + settleMs - _now();
    if (wait > 0) {
      _scheduleSettle();
      return;
    }
    _progressTimer?.cancel();
    _progressTimer = null;
    _started = false;
    final count = _total;
    _total = 0;
    _added = 0;
    if (count > 0) onAddProgress?.call(count, count);
    onAddEnd?.call(count);
  }

  void _reportProgress() {
    if (_progressTimer != null) return;
    final wait = _lastProgressAt + progressIntervalMs - _now();
    if (wait <= 0) {
      _emitProgress();
    } else {
      _progressTimer = _timer(Duration(milliseconds: wait), () {
        _progressTimer = null;
        _emitProgress();
      });
    }
  }

  void _emitProgress() {
    if (_pending.isEmpty) return;
    _lastProgressAt = _now();
    onAddProgress?.call(_added, _total);
  }
}
