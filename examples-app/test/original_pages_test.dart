import 'dart:convert';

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
  test('cluster labels follow the Android sample', () {
    expect(
      [1, 100, 101, 200, 201, 1000, 1001].map(clusterCountLabel),
      ['1', '100', '100+', '100+', '200+', '200+', '1k+'],
    );
  });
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
