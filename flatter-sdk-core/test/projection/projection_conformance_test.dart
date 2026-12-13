import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shared_vectors.dart';

void main() {
  test('Web Mercator matches the shared projection vectors', () {
    final vectors = fixture('projection-expected').toList();
    expect(vectors, isNotEmpty);
    for (final row in vectors) {
      final a = double.parse(row[1]);
      final b = double.parse(row[2]);
      final (x, y) = switch (row.first) {
        'project' => switch (WebMercator.project(GeoPoint.fromLatLong(a, b))) {
            ProjectedPoint(:final x, :final y) => (x, y),
          },
        'unproject' => switch (WebMercator.unproject(ProjectedPoint(a, b))) {
            GeoPointInterface(:final latitude, :final longitude) => (
                latitude,
                longitude
              ),
          },
        _ => throw StateError(row.first),
      };
      expect(x, closeTo(double.parse(row[3]), 0.000001), reason: row.join('|'));
      expect(y, closeTo(double.parse(row[4]), 0.000001), reason: row.join('|'));
    }
  });

  test('Projection preserves the Kotlin altitude contract', () {
    final input = GeoPoint(latitude: 35, longitude: 139);
    expect(WebMercator.unproject(WebMercator.project(input)).altitude, 0);
    final point = WGS84.unproject(WGS84.project(input));
    expect(point.altitude, isNull);
    expect(point.wrap().altitude, 0);
  });
}
