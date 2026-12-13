import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'hole_fixtures.dart';

void main() {
  final bridge = bridgeHolesIntoSingleRing;
  void single(Ring r) {
    expect(r, hasLength(10));
    expect(inside(r, 5, 5), isFalse);
    expect(inside(r, 2, 2), isTrue);
    expect(inside(r, 8, 8), isTrue);
    expect(inside(r, 11, 11), isFalse);
  }

  test('no holes', () => expect(bridge(outer, []), same(outer)));
  test('single hole', () => single(bridge(outer, [hole])));
  test('disjoint holes', () {
    final r = bridge(outer, disjoint);
    expect(inside(r, 2, 2), isFalse);
    expect(inside(r, 7, 7), isFalse);
    expect(inside(r, 5, 5), isTrue);
    expect(inside(r, 9, 9), isTrue);
  });
  test('winding', () {
    for (final a in [outer, outer.reversed.toList()]) {
      for (final b in [hole, hole.reversed.toList()]) {
        single(bridge(a, [b]));
      }
    }
  });
  test(
      'closed rings',
      () => single(bridge([
            ...outer,
            outer.first
          ], [
            [...hole, hole.first]
          ])));
  test(
      'degenerate hole',
      () => expect(
          bridge(outer, [
            [p(5, 5), p(6, 6)]
          ]),
          outer));
  for (final gap in [0.0, 1e-6]) {
    test('separation $gap', () {
      final r = bridge(outer, [hole], separation: gap);
      single(r);
      expect(r.map((v) => (v.latitude, v.longitude)).toSet(),
          hasLength(gap == 0 ? 8 : 10));
    });
  }
  for (final wrap in [false, true]) {
    test('world mask wrapAware=$wrap', () {
      final r = (wrap ? bridgeHolesIntoSingleRingWrapAware : bridge)(
          world, [sapporo()]);
      expect(maxStep(r) > 180, !wrap);
      expect(inside(r, 43.0653, 141.3571), isFalse);
      expect(inside(r, 35, 139), isTrue);
      expect(inside(r, -30, 20), isTrue);
    });
  }
  test(
      'no wrap needed',
      () => expect(bridgeHolesIntoSingleRingWrapAware(outer, [hole]),
          bridge(outer, [hole])));
}
