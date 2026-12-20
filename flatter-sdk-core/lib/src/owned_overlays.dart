import 'overlay_collector.dart';

/// What [OwnedOverlays.set] did.
class OwnedOverlaysChange<S> {
  const OwnedOverlaysChange({
    required this.states,
    required this.added,
    required this.removedIds,
    required this.ids,
    this.copied = const [],
  });

  /// The list as it goes to the map: each state replaced by the object that
  /// owns its id.
  final List<S> states;

  /// The states whose id was not owned before, in list order.
  final List<S> added;

  /// The owned ids the list no longer has.
  final List<String> removedIds;

  /// Every id owned now.
  final Set<String> ids;

  /// The owned states whose values changed by the copy: the ones the map
  /// has to look at again although they are the same objects. (A Dart
  /// addition: a Flutter content builds new objects with the same values on
  /// every rebuild, and handing those over again each time would redraw.)
  final List<S> copied;
}

/// The overlays one bulk overlay (`scope.markers(states)`,
/// `scope.circles(states)`, ...) has put on a map, kept in step with the list
/// it is given.
///
/// An id keeps the state object that first brought it. A later list may carry
/// a new object with that id; its values are copied into the first one
/// ([sync]) and the first one stays on the map. So the map keeps drawing the
/// object it was given, and what the app later changes on the newer object
/// does not reach the map — its values do, at the next list. android-sdk-core,
/// js-sdk-core and ios-sdk-core behave the same; the shared cases are
/// MapConductor/parity `vectors/owned-overlays.json`.
///
/// The copy is not reported to the collector state by state: the caller hands
/// the resulting list over in one go, and the renderer compares each state
/// with what it drew.
///
/// Only the ids this set added are its own: several bulk overlays and single
/// overlays can share one collector.
class OwnedOverlays<S extends ComponentState> {
  OwnedOverlays(this.sync);

  final void Function(S target, S source) sync;

  Map<String, S> _owned = const {};

  /// Every id owned now.
  Set<String> get ids => _owned.keys.toSet();

  int get size => _owned.length;

  /// Makes the owned set [states].
  OwnedOverlaysChange<S> set(List<S> states) {
    final previous = _owned;
    final next = <String, S>{};
    final added = <S>[];
    final copied = <S>[];
    List<S>? out;
    for (var index = 0; index < states.length; index++) {
      final state = states[index];
      final stable = next[state.id] ?? previous[state.id];
      if (stable == null) {
        next[state.id] = state;
        added.add(state);
      } else {
        next[state.id] = stable;
        if (!identical(stable, state)) {
          if (stable.mutations.silently(() => sync(stable, state))) {
            copied.add(stable);
          }
          // Copied only from the first object that differs.
          (out ??= states.sublist(0, index)).add(stable);
          continue;
        }
      }
      out?.add(next[state.id] as S);
    }
    final removedIds = [
      for (final id in previous.keys)
        if (!next.containsKey(id)) id,
    ];
    _owned = next;
    return OwnedOverlaysChange(
      states: out ?? states,
      added: added,
      removedIds: removedIds,
      ids: next.keys.toSet(),
      copied: copied,
    );
  }

  /// Lets go of every id; returns them, for the caller to take off the map.
  /// Nothing else is touched.
  Set<String> clear() {
    final ids = _owned.keys.toSet();
    _owned = const {};
    return ids;
  }
}
