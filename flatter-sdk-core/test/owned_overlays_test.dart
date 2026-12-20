import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  CircleState circle(String id, double radius) => CircleState(
      center: const GeoPoint.fromLatLong(0, 0), radiusMeters: radius, id: id);

  test('a copy into the object on the map is not reported write by write', () {
    final owned = OwnedOverlays<CircleState>(syncCircleState);
    final first = circle('a', 1);
    owned.set([first]);
    var heard = 0;
    first.mutations.listen(() => heard++);

    final change = owned.set([circle('a', 2)]);

    expect(first.radiusMeters, 2);
    expect(heard, 0);
    expect(change.states.single, same(first));
    expect(change.added, isEmpty);
    // Writes after the copy are reported again.
    first.radiusMeters = 3;
    expect(heard, 1);
  });

  test('only a copy that changed a value is reported as copied', () {
    final owned = OwnedOverlays<CircleState>(syncCircleState);
    final first = circle('a', 1);
    owned.set([first]);
    expect(owned.set([circle('a', 1)]).copied, isEmpty);
    expect(owned.set([circle('a', 2)]).copied, [same(first)]);
  });

  test('the list is handed back as is when every object is the owned one', () {
    final owned = OwnedOverlays<CircleState>(syncCircleState);
    final list = [circle('a', 1), circle('b', 2)];
    owned.set(list);
    expect(owned.set(list).states, same(list));
  });

  test('a repeated id in one list keeps the first object', () {
    final owned = OwnedOverlays<CircleState>(syncCircleState);
    final first = circle('a', 1);
    final change = owned.set([first, circle('a', 5)]);
    expect(change.added, [same(first)]);
    expect(change.states, [same(first), same(first)]);
    expect(first.radiusMeters, 5);
  });

  test('syncMarkerState copies every value, the animation included', () {
    void onClick(MarkerState _) {}
    final target = MarkerState(position: const GeoPoint.fromLatLong(0, 0), id: 'm');
    final source = MarkerState(
      position: const GeoPoint.fromLatLong(1, 2),
      id: 'm',
      extra: 'x',
      zIndex: 3,
      clickable: false,
      draggable: true,
      animation: MarkerAnimation.Bounce,
      onClick: onClick,
    );
    syncMarkerState(target, source);
    expect(target.position, source.position);
    expect(target.extra, 'x');
    expect(target.zIndex, 3);
    expect(target.clickable, isFalse);
    expect(target.draggable, isTrue);
    expect(target.getAnimation(), MarkerAnimation.Bounce);
    expect(target.onClick, same(onClick));
  });
}
