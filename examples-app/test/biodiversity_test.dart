import 'package:flutter_test/flutter_test.dart';
import 'package:mapconductor_examples/biodiversity.dart';

void main() {
  test('GBIF filter and period follow CloudQuery', () {
    final query = Biodiversity();
    expect(query.where, [
      'all',
      [
        '==',
        ['get', 'class'],
        'Aves',
      ],
      [
        '==',
        ['get', 'year'],
        2024,
      ],
    ]);
    query.monthly = true;
    expect(query.where.last, [
      '==',
      ['get', 'month'],
      5,
    ]);
    expect(query.where[2], [
      '>=',
      ['get', 'year'],
      2010,
    ]);
    expect(
      query.request([122, 24, 154, 46])['aggregate']['metrics']['species'],
      ['countDistinct', 'species'],
    );
  });
  test('geohash bounding box', () {
    expect(
      Biodiversity.geohashBounds('u4pruydqqvj')[0],
      closeTo(10.40744, .00001),
    );
    expect(precisionFor(5), lessThan(precisionFor(15)));
  });
}
