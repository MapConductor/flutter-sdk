import 'dart:io';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final cases = File('test/resources/polygon-hole-union-fixture.txt')
      .readAsLinesSync()
      .where((s) => s.isNotEmpty && !s.startsWith('#'))
      .join('\n')
      .split('case|')
      .skip(1);
  test('shared Android fixture is populated',
      () => expect(cases.length, greaterThanOrEqualTo(20)));
  for (final data in cases) {
    final rows = data.trim().split('\n'), header = rows.first.split('|');
    test(header.first, () {
      final unit = double.parse(header[1]),
          lon = double.parse(header[2]),
          lat = double.parse(header[3]),
          expected = double.parse(header[4]);
      final holes = <List<GeoPointInterface>>[];
      List<GeoPointInterface>? outer;
      for (final row in rows.skip(1)) {
        final values =
            row.split('|').last.split(',').map(double.parse).toList();
        final ring = [
          for (int i = 0; i < values.length; i += 2)
            GeoPoint.fromLatLong(
                lat + values[i + 1] * unit, lon + values[i] * unit)
        ];
        if (row.startsWith('outer|')) {
          outer = ring;
        } else {
          holes.add(ring);
        }
      }
      final state =
          PolygonState(id: 'fixture', points: outer ?? [], holes: holes);
      final result = state.unionHoles();
      expect(result.points, same(state.points));
      expect(result.id, state.id);
      double area = 0;
      for (final ring in result.holes) {
        double sum = 0;
        var b = ring.last;
        for (final a in ring) {
          sum += (b.longitude - lon) * (a.latitude - lat) -
              (a.longitude - lon) * (b.latitude - lat);
          b = a;
        }
        expect(sum, isNegative);
        area -= sum / (2 * unit * unit);
      }
      expect(area, closeTo(expected, expected * 1e-6));
    });
  }
}
