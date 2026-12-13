import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const tokyo = GeoPoint.fromLatLong(35.6812, 139.7671);
  final current = MapCameraPosition(
      position: tokyo,
      zoom: 12,
      bearing: 30,
      tilt: 45,
      paddings: const MapPaddings(top: 10, left: 20, bottom: 30, right: 40));
  List<double> sides(MapPaddingsInterface p) =>
      [p.top, p.left, p.bottom, p.right];
  MapCameraPosition target(MapPaddings p) => MapCameraPosition(
      position: tokyo, zoom: 12, bearing: 0, tilt: 0, paddings: p);
  test('unset sides copy from current', () {
    final result = target(const MapPaddings(top: 300)).resolvedOnto(current);
    expect(sides(result.paddings!), [300, 20, 30, 40]);
    expect((result.paddings as MapPaddings).isFullySpecified, isTrue);
  });
  test(
      'all unset copies all',
      () => expect(
          sides(target(const MapPaddings()).resolvedOnto(current).paddings!),
          [10, 20, 30, 40]));
  test(
      'explicit zero is honoured',
      () => expect(
          sides(target(const MapPaddings(top: 0, right: 0))
              .resolvedOnto(current)
              .paddings!),
          [0, 20, 30, 0]));
  test(
      'omitted paddings still mean zeros',
      () => expect(
          sides(MapCameraPosition(position: tokyo)
              .resolvedOnto(current)
              .paddings!),
          [0, 0, 0, 0]));
  test('unresolved reads zero and keeps flags', () {
    const p = MapPaddings(top: 300);
    expect(sides(p), [300, 0, 0, 0]);
    expect(p.isTopSpecified, isTrue);
    expect(p.isLeftSpecified || p.isBottomSpecified || p.isRightSpecified,
        isFalse);
    expect(MapPaddings.from(p), same(p));
    expect((target(p).copy(zoom: 5).paddings as MapPaddings).isLeftSpecified,
        isFalse);
  });
  test('null current paddings fill with zero', () {
    final result = target(const MapPaddings(bottom: 50))
        .resolvedOnto(MapCameraPosition(position: tokyo, paddings: null));
    expect(sides(result.paddings!), [0, 0, 50, 0]);
  });
  test('fast path needs all sides', () {
    final full =
            target(const MapPaddings(top: 1, left: 2, bottom: 3, right: 4)),
        partial = target(const MapPaddings(top: 1));
    expect(full.resolvedOnto(current), same(full));
    expect(partial.resolvedOnto(current), isNot(same(partial)));
  });
  test('four arguments are fully specified', () {
    expect(
        const MapPaddings(top: 0, left: 0, bottom: 0, right: 0)
            .isFullySpecified,
        isTrue);
    expect(MapPaddings.Zeros.isFullySpecified, isTrue);
    expect(
        const MapPaddings(top: 1, left: 2, bottom: 3, right: 4)
            .isFullySpecified,
        isTrue);
  });
}
