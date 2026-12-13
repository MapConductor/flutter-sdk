import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'hole_fixtures.dart';

void main() {
  void check(List<Ring> holes, List<(double, double)> filled,
      List<(double, double)> empty,
      {double? area}) {
    final rings = splitPolygonWithHolesIntoSimpleRings(
        area == null ? world : outer, holes);
    expect(rings, hasLength(holes.length + 1));
    for (final r in rings) {
      expect(polygonSignedArea(r), greaterThan(0));
      expect(maxStep(r), lessThanOrEqualTo(180));
    }
    if (area != null)
      expect(rings.map(polygonSignedArea).reduce((a, b) => a + b),
          closeTo(area, 1e-9));
    for (final (y, x) in [...filled, ...empty]) {
      expect(rings.any((r) => inside(r, y, x)), filled.contains((y, x)),
          reason: '($y,$x)');
    }
  }

  test('no holes', () => check([], [(5, 5)], [], area: 100));
  test(
      'single hole',
      () => check([hole], [(2, 2), (8, 8), (5, 8), (5, 2)], [(5, 5), (11, 5)],
          area: 96));
  test(
      'triangle',
      () => check([
            [p(6, 5), p(4, 6), p(4, 4)]
          ], [
            (2, 2),
            (8, 8)
          ], [
            (4.7, 5)
          ], area: 98));
  test('disjoint holes',
      () => check(disjoint, [(5, 5), (9, 1)], [(2, 2), (7, 7)], area: 92));
  test(
      'Sapporo',
      () => check(
          [sapporo()],
          [(35, 139), (-30, 20), (43.07, 150), (43.07, 100)],
          [(43.0653, 141.3571)]));
  test(
      'two Sapporo holes',
      () => check([
            sapporo(.35),
            [
              p(43.06035050410283, 141.31990479539704),
              p(43.038284739487004, 141.33324693662706),
              p(43.049062034871525, 141.28690055130158)
            ]
          ], [
            (44, 140),
            (42, 140),
            (46, 143),
            (40, 143),
            (43.06, 141.5),
            (0, 0),
            (-45, -90)
          ], [
            (43.0653, 141.3571 + .35),
            (43.0493, 141.3133)
          ]));
  test('blocked bridges fall back to a narrow cut', () {
    final rings = splitPolygonWithHolesIntoSimpleRings(
        outer, [hole, rect(3, 1, 7, 2), rect(3, 8, 7, 9)]);
    for (final x in [1.5, 5.0, 8.5]) {
      expect(rings.any((r) => inside(r, 5, x)), isFalse);
    }
    expect(rings.any((r) => inside(r, 5, 3)), isTrue);
  });
}
