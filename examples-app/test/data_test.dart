import 'package:flutter_test/flutter_test.dart';
import 'package:mapconductor_examples/data.dart';
import 'package:mapconductor_examples/catalog.dart';
import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('all routes', () => expect(catalog.length, 44));
  for (final id in [
    'kml-layer',
    'boston-roads',
    'boston-buildings',
    'marker-streettree',
    'marker-postoffice',
    'geojson-layer',
    'geojson-basic',
  ]) {
    test(id, () async {
      final lat = id.startsWith('boston') ? 42.35545 : 35.68;
      final lng = id.startsWith('boston') ? -71.0605 : 139.767;
      const d = .02;
      final bounds = GeoRectBounds(
        southWest: GeoPoint.fromLatLong(lat - d, lng - d),
        northEast: GeoPoint.fromLatLong(lat + d, lng + d),
      );
      for (int i = 0; i < (id == 'boston-buildings' ? 3 : 1); i++) {
        final rows =
            (await dataset(id, bounds, variant: i))['features'] as List;
        expect(rows, isNotEmpty);
        if (id == 'marker-postoffice') expect(rows.length, 24526);
        if (id == 'kml-layer') {
          expect(rows.length, 5);
          expect(rows[2]['properties']['category'], 'station');
          expect(
            rows.first['properties']['description'],
            contains('Imperial Palace'),
          );
          expect(rows.first['geometry']['coordinates'], hasLength(2));
        }
      }
    });
  }
}
