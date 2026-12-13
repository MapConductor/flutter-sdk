import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mapconductor_examples/archive.dart';
import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Hilbert IDs use the PMTiles order', () {
    expect(Archive.tileId(0, 0, 0), 0);
    expect(Archive.tileId(1, 0, 1), 2);
    expect(Archive.tileId(1, 1, 0), 4);
  });
  for (final (name, lat, lon, z) in [
    ('florence', 43.77, 11.255, 13),
    ('whitney', 36.578, -118.292, 11),
  ]) {
    test('read $name sample', () async {
      final a = Archive(await rootBundle.load('assets/$name.pmtiles'));
      final p = WebMercator.project(GeoPoint.fromLatLong(lat, lon));
      final tile = a.getTile(
        z,
        ((1 + p.x / WEB_MERCATOR_MAX_EXTENT_METERS) * (1 << (z - 1))).floor(),
        ((1 - p.y / WEB_MERCATOR_MAX_EXTENT_METERS) * (1 << (z - 1))).floor(),
      );
      expect(tile, isNotEmpty);
      final x = ((1 + p.x / WEB_MERCATOR_MAX_EXTENT_METERS) * (1 << (z - 1)))
          .floor();
      final y = ((1 - p.y / WEB_MERCATOR_MAX_EXTENT_METERS) * (1 << (z - 1)))
          .floor();
      final client = HttpClient();
      addTearDown(() => client.close(force: true));
      final raw = await a.raw(z, x, y, client, null);
      final output = a.subset(
        {Archive.tileId(z, x, y): raw!},
        [lon - .01, lat - .01, lon + .01, lat + .01],
      );
      final saved = Archive(ByteData.sublistView(output));
      expect(saved.getTile(z, x, y), tile);
      expect(saved.getTile(z, x + 1, y), isNull);
      expect(saved.root.length, 1);
      expect(output.length, lessThan(a.data.lengthInBytes));
      if (name == 'whitney')
        expect(String.fromCharCodes(tile!.sublist(8, 12)), 'WEBP');
      if (name == 'florence') expect(tile!.first, 26);
      expect(a.getTile(22, 0, 0), isNull);
    });
  }
}
