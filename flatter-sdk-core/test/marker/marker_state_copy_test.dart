import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

const _position = GeoPoint.fromLatLong(35, 139);
const _moved = GeoPoint.fromLatLong(36, 140);

MarkerState makeState({MarkerAnimation? animation}) =>
    MarkerState(position: _position, id: 'm1', animation: animation);

void main() {
  test('copy carries animation', () {
    final copied =
        makeState(animation: MarkerAnimation.Bounce).copy(position: _moved);
    expect(copied.getAnimation(), MarkerAnimation.Bounce);
  });

  test('copy can replace or clear animation', () {
    final original = makeState(animation: MarkerAnimation.Bounce);
    expect(original.copy(animation: MarkerAnimation.Drop).getAnimation(),
        MarkerAnimation.Drop);
    expect(original.copy(animation: null).getAnimation(), isNull);
  });

  test('copy keeps animation set after construction', () {
    final original = makeState()..animate(MarkerAnimation.Drop);
    expect(original.copy().getAnimation(), MarkerAnimation.Drop);
  });

  test('copy keeps other properties', () {
    final original = MarkerState(
        position: _position,
        id: 'm1',
        animation: MarkerAnimation.Bounce,
        zIndex: 7,
        clickable: false,
        draggable: true);
    final copied = original.copy();
    expect(copied.zIndex, 7);
    expect(copied.clickable, isFalse);
    expect(copied.draggable, isTrue);
    expect(copied.getAnimation(), MarkerAnimation.Bounce);
  });

  test('copy recalculates derived IDs', () {
    final original = MarkerState(position: _position);
    final copied = original.copy(position: _moved);
    expect(copied.id, isNot(original.id));
    expect(copied.id, MarkerState(position: _moved).id);
  });

  test('copy drops a source explicit ID', () {
    expect(makeState().copy(position: _moved).id, isNot('m1'));
  });

  test('copy accepts an explicit ID', () {
    final original = makeState();
    expect(original.copy(id: 'm1', position: _moved).id, 'm1');
    expect(original.copy(id: 'm2').id, 'm2');
  });

  test('onAdded is carried in copies and excluded from fingerprints', () {
    final original = makeState();
    final fingerprint = original.fingerPrint();
    void onAdded(MarkerState _) {}
    original.onAdded = onAdded;
    expect(original.copy(id: original.id).onAdded, same(onAdded));
    expect(original.fingerPrint(), fingerprint);
  });
}
