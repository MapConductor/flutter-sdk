import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const a = GeoPoint.fromLatLong(35, 139);
  const b = GeoPoint.fromLatLong(36, 140);
  const c = GeoPoint.fromLatLong(35, 140);

  test('circle copy derives a new ID or accepts the passed ID', () {
    final base = CircleState(center: a, radiusMeters: 100, id: 'c1');
    final moved = base.copy(center: b);
    expect(moved.id, isNot('c1'));
    expect(moved.id, CircleState(center: b, radiusMeters: 100).id);
    expect(base.copy(id: 'c1', center: b).id, 'c1');
  });

  test('polyline copy derives a new ID or accepts the passed ID', () {
    final base = PolylineState(points: [a, b], id: 'l1');
    final moved = base.copy(points: [a, c]);
    expect(moved.id, isNot('l1'));
    expect(moved.id, PolylineState(points: [a, c]).id);
    expect(base.copy(id: 'l1', points: [a, c]).id, 'l1');
  });

  test('polygon copy derives a new ID or accepts the passed ID', () {
    final base = PolygonState(points: [a, b, c], id: 'p1');
    final moved = base.copy(points: [a, b, c, a]);
    expect(moved.id, isNot('p1'));
    expect(moved.id, PolygonState(points: [a, b, c, a]).id);
    expect(base.copy(id: 'p1', points: [a, c, b]).id, 'p1');
  });

  test('circle snapshots record changes by field', () {
    final circle = CircleState(center: a, radiusMeters: 100);
    final snapshot = circle.captureValues();
    final fingerprint = circle.fingerPrint();
    circle.center = b;
    circle.radiusMeters = 200;
    expect(circle.changeMaskSince(snapshot, true), 3);
    expect(circle.snapshotFingerPrint(snapshot), fingerprint);
  });

  test(
      'equal polygon lists are ignored and clickable changes do not affect rendering',
      () {
    final polygon = PolygonState(points: [
      a,
      b,
      c
    ], holes: [
      [a, b, c]
    ]);
    var changes = 0;
    polygon.mutations.listen(() => changes++);
    final initial = polygon.fingerPrint();
    polygon.points = [a, b, c];
    polygon.holes = [
      [a, b, c]
    ];
    expect(changes, 0);
    polygon.clickable = false;
    expect(changes, 1);
    expect(polygon.fingerPrint(), initial);
  });
}
