import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('hex cell selection and deduplication consume MarkerState', () {
    final geocell = HexGeocell.defaultGeocell();
    final tokyo = MarkerState(
        id: 'tokyo', position: const GeoPoint.fromLatLong(35.68, 139.77));
    final osaka = MarkerState(
        id: 'osaka', position: const GeoPoint.fromLatLong(34.69, 135.50));
    const zoom = 4.0;
    final expected =
        geocell.latLngToHexCell(position: tokyo.position, zoom: zoom);
    expect(geocell.enclosingCellOf(points: [tokyo], zoom: zoom), expected);
    final cells = geocell
        .hexCellsForPointsWithId(points: [tokyo, osaka, tokyo], zoom: zoom);
    expect(cells, hasLength(2));
    expect(cells.firstWhere((state) => state.id == 'tokyo').cell, expected);
    expect(cells.map((state) => state.id), unorderedEquals(['tokyo', 'osaka']));
  });
}
