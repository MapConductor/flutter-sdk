// Items stacked as markers are: zIndex, then lower on screen, then further
// left; the same order keeps the given order.

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const p = GeoPoint.fromLatLong;
  List<String> sort(List<(String, int?, GeoPoint)> items,
          {double heading = 0, double origin = 0}) =>
      [
        for (final item in sortByMarkerDrawOrder(
            items, (it) => it.$2, (it) => it.$3,
            headingDegrees: heading, originLongitude: origin))
          item.$1,
      ];

  test('zIndex first, null as 0', () {
    expect(
        sort([('high', 1, p(36, 139)), ('none', null, p(35, 139)),
            ('low', -1, p(34, 139))]),
        ['low', 'none', 'high']);
  });

  test('then the one lower on screen, then the one further left', () {
    expect(sort([('south', null, p(35, 139)), ('north', 0, p(36, 139))]),
        ['north', 'south']);
    expect(sort([('west', null, p(35, 138)), ('east', null, p(35, 139))]),
        ['east', 'west']);
  });

  test('turns with the map', () {
    expect(
        sort([('south', null, p(35, 139)), ('north', null, p(36, 139))],
            heading: 180, origin: 139),
        ['south', 'north']);
  });

  test('keeps the given order for the same draw order', () {
    final at = p(35, 139);
    expect(sort([('a', null, at), ('b', 0, at), ('c', null, at)]),
        ['a', 'b', 'c']);
    expect(sort([('c', 0, at), ('a', null, at), ('b', null, at)]),
        ['c', 'a', 'b']);
  });
}
