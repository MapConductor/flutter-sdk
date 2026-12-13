import 'dart:convert';

import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mapconductor_examples/main.dart';
import 'package:mapconductor_examples/data.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'marker showcase keeps 16 source positions and Kotlin snippets',
    () async {
      final rows = jsonDecode(
        await rootBundle.loadString('assets/markers.json'),
      ) as List;
      expect(rows, hasLength(16));
      expect(rows.first.take(2), [.018, .004]);
      expect(rows[4][2], 'DefaultIcon()');
      expect(rows[11][2], contains('cluster_red.png'));
      expect(rows.last[2], contains('304マイル'));
    },
  );
  test(
    'office cluster hull omits interior points and duplicate coordinates',
    () {
      const a = GeoPoint.fromLatLong(35, 139),
          b = GeoPoint.fromLatLong(36, 139),
          c = GeoPoint.fromLatLong(35, 140),
          p = GeoPoint.fromLatLong(35.1, 139.1);
      expect(officeHull([p, b, c, a, b]), unorderedEquals([a, b, c]));
    },
  );
  test('Boston area selection follows encoded levels', () async {
    final data = await rootBundle.load('assets/boston/boston-downtown.bin');
    final counts = [
      for (int i = 0; i < 3; i++) boston(data, area, area: i).length,
    ];
    expect(counts[0], greaterThan(0));
    expect(counts[1], greaterThan(counts[0]));
    expect(counts[2], greaterThan(counts[1]));
  });
  test('PMTiles vector and offline map initial cameras', () {
    final florence = initial('pmtiles');
    expect(florence.position.latitude, 43.7696);
    expect(florence.position.longitude, 11.2558);
    expect(florence.zoom, 14);
    expect(initial('offline-map').zoom, 13);
    expect(initial('boston-roads').zoom, 14);
  });
}
