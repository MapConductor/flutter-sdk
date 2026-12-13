import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// Models a renderer that creates native objects before handing over admission.
class RecordingMap {
  RecordingMap(this.events);

  final List<String> events;
  final ids = <String>{};
  Set<String> failIds = {};

  Future<void> show(OverlayAddedTracker<MarkerState> tracker,
      List<MarkerState> states) async {
    final sourceIds = overlayStateIds(states);
    ids.retainAll(sourceIds);
    for (final state in states) {
      if (!failIds.contains(state.id) && ids.add(state.id)) {
        events.add('native:${state.id}');
      }
    }
    await tracker.synced(this, states, (state) => ids.contains(state.id),
        sourceIds: sourceIds);
  }
}

void main() {
  late List<String> events;
  late OverlayAddedTracker<MarkerState> tracker;
  late RecordingMap map;

  MarkerState marker(int n,
          {OnMarkerEventHandler? callback, bool record = true}) =>
      MarkerState(
        id: 'p$n',
        position: GeoPoint(latitude: n.toDouble(), longitude: 0),
        onAdded: callback ??
            (record ? (state) => events.add('onAdded:${state.id}') : null),
      );

  setUp(() {
    events = [];
    tracker = OverlayAddedTracker((state) => state.onAdded);
    map = RecordingMap(events);
  });

  test('onAdded runs once after native objects have been created', () async {
    await map.show(tracker, List.generate(3, (i) => marker(i)));
    expect(events, [
      'native:p0',
      'native:p1',
      'native:p2',
      'onAdded:p0',
      'onAdded:p1',
      'onAdded:p2'
    ]);
  });

  test('in-place changes and resubmitting current states do not notify',
      () async {
    final states = [marker(0), marker(1)];
    await map.show(tracker, states);
    events.clear();
    states[0].zIndex = 7;
    states[1].onAdded = (_) => events.add('replacement');
    await map.show(tracker, states);
    expect(events, isEmpty);
  });

  test('removing and re-adding an ID notifies again', () async {
    final a = marker(0);
    final b = marker(1);
    await map.show(tracker, [a, b]);
    await map.show(tracker, [a]);
    events.clear();
    await map.show(tracker, [a, b]);
    expect(events, ['native:p1', 'onAdded:p1']);
  });

  test('one throwing callback does not stop the batch', () async {
    await map.show(tracker, [
      marker(0),
      marker(1, callback: (_) {
        throw StateError('callback error');
      }),
      marker(2)
    ]);
    expect(events.where((event) => event.startsWith('onAdded')),
        ['onAdded:p0', 'onAdded:p2']);
  });

  test('admission failure delays onAdded until the map adds the state',
      () async {
    final states = [marker(0), marker(1)];
    map.failIds = {'p1'};
    await map.show(tracker, states);
    expect(events, ['native:p0', 'onAdded:p0']);
    events.clear();
    map.failIds = {};
    await map.show(tracker, states);
    expect(events, ['native:p1', 'onAdded:p1']);
  });

  test(
      'clearing has no callback and a new controller has a fresh admission set',
      () async {
    final states = [marker(0), marker(1)];
    await map.show(tracker, states);
    events.clear();
    map.ids.clear();
    expect(events, isEmpty);
    await RecordingMap(events).show(tracker, states);
    expect(events, ['native:p0', 'native:p1', 'onAdded:p0', 'onAdded:p1']);
  });

  test(
      'batch listeners run before individual callbacks and include states without callbacks',
      () async {
    final remove = OverlayAddedListeners.add(
      (states) =>
          events.add('heard:${states.map((state) => state.id).join(',')}'),
    );
    addTearDown(remove);
    final states = [marker(0), marker(1, record: false)];
    await map.show(tracker, states);
    await map.show(tracker, states);
    remove();
    await map.show(tracker, [...states, marker(2, record: false)]);
    expect(events,
        ['native:p0', 'native:p1', 'heard:p0,p1', 'onAdded:p0', 'native:p2']);
  });
}
