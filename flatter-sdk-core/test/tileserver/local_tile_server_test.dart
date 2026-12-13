import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('standard tiles have ratio 1', () {
    expect(parseTileCoordinate('100.png'), (y: 100, pixelRatio: 1));
  });
  test('TomTom retina tiles have ratio 2', () {
    expect(parseTileCoordinate('100@2x.png'), (y: 100, pixelRatio: 2));
  });
  test('tiles can specify ratio 3', () {
    expect(parseTileCoordinate('100@3x.png'), (y: 100, pixelRatio: 3));
  });
  test('nonnumeric filenames are not tile coordinates', () {
    expect(parseTileCoordinate('tile@2x.png'), isNull);
  });
  test('unsupported pixel ratios and negative y are rejected', () {
    expect(parseTileCoordinate('100@4x.png'), isNull);
    expect(parseTileCoordinate('100@0x.png'), isNull);
    expect(parseTileCoordinate('-1.png'), isNull);
  });
}
