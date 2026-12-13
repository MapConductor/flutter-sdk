import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

typedef Ring = List<GeoPointInterface>;
Ring rect(double a, double b, double c, double d) => [
      GeoPoint.fromLatLong(a, b),
      GeoPoint.fromLatLong(a, d),
      GeoPoint.fromLatLong(c, d),
      GeoPoint.fromLatLong(c, b)
    ];
double area(Ring ring) {
  var p = ring.last;
  double sum = 0;
  for (final q in ring) {
    sum += p.longitude * q.latitude - p.latitude * q.longitude;
    p = q;
  }
  return sum / 2;
}

bool inside(double lat, double lng, Ring ring) {
  bool hit = false;
  var p = ring.last;
  for (final q in ring) {
    if ((p.latitude > lat) != (q.latitude > lat) &&
        lng <
            p.longitude +
                (lat - p.latitude) *
                    (q.longitude - p.longitude) /
                    (q.latitude - p.latitude)) hit = !hit;
    p = q;
  }
  return hit;
}

void main() {
  final a = rect(0, 0, 2, 2), b = rect(1, 1, 3, 3);
  test('twoOverlappingSquares_mergeIntoOneClockwiseRing', () {
    final r = unionHoleRings([a, b]).single;
    expect(area(r), closeTo(-7, 1e-6));
    expect(inside(.5, .5, r) && inside(2.5, 2.5, r), isTrue);
  });
  test('threeSquareChain_mergesIntoOneRing', () {
    final r =
        unionHoleRings([a, rect(.5, 1.5, 1.5, 3.5), rect(0, 3, 2, 5)]).single;
    for (final x in [1.0, 2.5, 4.0]) expect(inside(1, x, r), isTrue);
  });
  test('disjointSquares_remainSeparateWithSameAreas', () {
    final merged = unionHoleRings([rect(0, 0, 1, 1), rect(5, 5, 6, 6)]);
    expect(merged, hasLength(2));
    expect(merged.map(area), everyElement(closeTo(-1, 1e-6)));
  });
  test(
      'containedSquare_isAbsorbedByOuter',
      () => expect(
          area(unionHoleRings([rect(0, 0, 4, 4), rect(1, 1, 2, 2)]).single),
          closeTo(-16, 1e-6)));
  test('identicalSquares_collapseToOne',
      () => expect(area(unionHoleRings([a, a]).single), closeTo(-4, 1e-6)));
  test(
      'edgeSharingSquares_mergeWithoutSlit',
      () => expect(area(unionHoleRings([a, rect(0, 2, 2, 4)]).single),
          closeTo(-8, 1e-6)));
  test('farFromOrigin_tokyoCoordinates_keepPrecision', () {
    final r = unionHoleRings([
      rect(35.68, 139.76, 35.682, 139.762),
      rect(35.681, 139.761, 35.683, 139.763)
    ]).single;
    expect(inside(35.681, 139.761, r) && inside(35.6825, 139.7625, r), isTrue);
    expect(area(r), closeTo(-7e-6, 7e-10));
  });
  test('selfIntersectingBowtie_doesNotCrash', () {
    final merged = unionHoleRings([
      [a[0], a[2], a[1], a[3]],
      rect(.5, .5, 1.5, 1.5)
    ]);
    expect(merged, isNotEmpty);
    for (final r in merged) {
      expect(r.length, greaterThanOrEqualTo(3));
      expect(
          r.every((p) => p.latitude.isFinite && p.longitude.isFinite), isTrue);
    }
  });
  test('degenerateInputs_returnOriginalInstance', () {
    for (final holes in <List<Ring>>[
      [],
      [a],
      [a, []]
    ]) expect(unionHoleRings(holes), same(holes));
  });
  test('sampledMembership_matchesInputCoverage', () {
    final holes = [a, b, rect(10, 10, 11, 11)], merged = unionHoleRings(holes);
    for (double y = -.5; y <= 11.5; y += .37) {
      for (double x = -.5; x <= 11.5; x += .37) {
        expect(merged.any((r) => inside(y, x, r)),
            holes.any((r) => inside(y, x, r)),
            reason: '$y,$x');
      }
    }
  });
  test('union preserves the original and in-place variant keeps its identity',
      () {
    final state = PolygonState(
        points: rect(-1, -1, 4, 4), holes: [a, b], id: 'example', extra: 3);
    final merged = state.union();
    expect(merged.holes, hasLength(1));
    expect(merged.extra, 3);
    expect(state.holes, hasLength(2));
    expect(state.unionHolesInPlace(), same(state));
    expect(state.holes, hasLength(1));
  });
}
