import 'dart:typed_data';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

MarkerAnimationOverlayEntry _entry(String id, void Function() onFinished) =>
    MarkerAnimationOverlayEntry(
      id: id,
      state: MarkerState(id: id, position: const GeoPoint.fromLatLong(0, 0)),
      icon: BitmapIcon(
        bitmap: Uint8List(0),
        anchor: Offset.zero,
        size: Size.zero,
      ),
      animation: MarkerAnimation.Bounce,
      durationMillis: 2000,
      onFinished: onFinished,
    );

/// The rules of ios-sdk-core's MarkerAnimationStore (MapConductor/parity).
void main() {
  test('an animation leaves when it finishes, once', () {
    final store = MarkerAnimationStore();
    var changes = 0;
    store.addListener(() => changes++);
    var finished = 0;
    store.start(_entry('a', () => finished++));
    expect(store.entries.map((e) => e.id), ['a']);

    store.entries.single.onFinished();
    expect(store.entries, isEmpty);
    expect(finished, 1);
    expect(changes, 2);
  });

  test('a new animation of a marker finishes the old one first', () {
    final store = MarkerAnimationStore();
    final finished = <String>[];
    store.start(_entry('a', () => finished.add('old')));
    final old = store.entries.single;
    store.start(_entry('a', () => finished.add('new')));
    expect(finished, ['old']);
    expect(store.entries, hasLength(1));

    // The old one's view finishing late does not take the new one off.
    old.onFinished();
    expect(store.entries, hasLength(1));
    expect(finished, ['old']);
  });

  test('cancel takes it off without finishing it', () {
    final store = MarkerAnimationStore();
    var finished = 0;
    store.start(_entry('a', () => finished++));
    store.cancel('a');
    expect(store.entries, isEmpty);
    expect(finished, 0);
  });

  test('finishAll finishes every one', () {
    final store = MarkerAnimationStore();
    final finished = <String>[];
    store.start(_entry('a', () => finished.add('a')));
    store.start(_entry('b', () => finished.add('b')));
    store.finishAll();
    expect(finished, ['a', 'b']);
    expect(store.entries, isEmpty);
  });
}
