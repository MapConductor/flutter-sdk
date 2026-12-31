// A bubble stacks as the marker it belongs to.

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

InfoBubbleEntry _bubble(String id, double lat, double lng,
        [int? Function()? zIndex]) =>
    InfoBubbleEntry(
      id: id,
      positionProvider: () => GeoPoint.fromLatLong(lat, lng),
      zIndexProvider: zIndex,
      content: id,
    );

List<String> _ids(List<InfoBubbleEntry> list) => [for (final b in list) b.id];

void main() {
  test('the bubble of the marker lower on screen is in front, '
      'whatever the add order', () {
    // info-bubble-multiple: Pier 39 is added last but is north of Coit Tower.
    final bridge = _bubble('golden-gate-bridge', 37.8199, -122.4783, () => null);
    final tower = _bubble('coit-tower', 37.8024, -122.4058, () => null);
    final pier = _bubble('pier-39', 37.8087, -122.4098, () => null);
    const expected = ['golden-gate-bridge', 'pier-39', 'coit-tower'];
    expect(_ids(sortInfoBubblesForStacking([bridge, tower, pier])), expected);
    expect(_ids(sortInfoBubblesForStacking([tower, pier, bridge])), expected);
  });

  test('follows the marker zIndex first, read when sorted', () {
    int? z = 1;
    final north = _bubble('north', 36, 139, () => z);
    final south = _bubble('south', 35, 139, () => null);
    expect(_ids(sortInfoBubblesForStacking([north, south])), ['south', 'north']);
    z = null;
    expect(_ids(sortInfoBubblesForStacking([north, south])), ['north', 'south']);
  });

  test('a bubble at a position stacks as a marker with no zIndex there', () {
    final atPoint = _bubble('point', 35, 139);
    final marker = _bubble('marker', 36, 139, () => 0);
    expect(_ids(sortInfoBubblesForStacking([atPoint, marker])),
        ['marker', 'point']);
  });

  test('turns with the map: at heading 180 the northern one is lower', () {
    final north = _bubble('north', 36, 139);
    final south = _bubble('south', 35, 139);
    expect(
        _ids(sortInfoBubblesForStacking([north, south],
            headingDegrees: 180, originLongitude: 139)),
        ['south', 'north']);
  });
}
