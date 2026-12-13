import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const sw = GeoPoint.fromLatLong(35.67, 139.75);
  const ne = GeoPoint.fromLatLong(35.69, 139.78);
  GeoRectBounds tokyo() => GeoRectBounds(southWest: sw, northEast: ne);

  test('the corners are the polygon ring', () {
    final rectangle = RectangleState(bounds: tokyo());
    final polygon = polygonOf(rectangle);
    expect(polygon.points, [
      sw,
      const GeoPoint.fromLatLong(35.67, 139.78),
      ne,
      const GeoPoint.fromLatLong(35.69, 139.75)
    ]);
    expect(polygon.id, 'rectangle:${rectangle.id}');
  });

  test('new bounds reshape the same polygon', () {
    final rectangle = RectangleState(bounds: tokyo(), id: 'area');
    final polygon = polygonOf(rectangle);
    rectangle.bounds = GeoRectBounds(
      southWest: const GeoPoint.fromLatLong(35, 139),
      northEast: const GeoPoint.fromLatLong(36, 140),
    );
    expect(polygonOf(rectangle), same(polygon));
    expect(polygon.points[2], const GeoPoint.fromLatLong(36, 140));
    expect(rectangle.id, 'area');
  });

  test('bounds are copied on construction and read', () {
    final bounds = tokyo();
    final rectangle = RectangleState(bounds: bounds);
    const other = GeoPoint.fromLatLong(40, 145);
    bounds.extend(other);
    expect(rectangle.bounds.northEast, ne);
    rectangle.bounds.extend(other);
    expect(rectangle.bounds.northEast, ne);
  });

  test('rectangle crosses the antimeridian by the shorter path', () {
    final rectangle = RectangleState(
        bounds: GeoRectBounds(
      southWest: const GeoPoint.fromLatLong(-20, 170),
      northEast: const GeoPoint.fromLatLong(-10, -170),
    ));
    expect(polygonOf(rectangle).points[1].longitude, 190);
  });

  test('empty bounds produce no polygon points', () {
    expect(polygonOf(RectangleState(bounds: GeoRectBounds())).points, isEmpty);
  });

  test('polygon taps and admission are delivered as rectangle callbacks', () {
    RectangleEvent? tapped;
    RectangleState? added;
    final rectangle = RectangleState(
        bounds: tokyo(),
        onClick: (event) => tapped = event,
        onAdded: (state) => added = state);
    final polygon = polygonOf(rectangle);
    const position = GeoPoint.fromLatLong(35.68, 139.76);
    polygon.onClick!(PolygonEvent(state: polygon, clicked: position));
    polygon.onAdded!(polygon);
    expect(tapped!.state, same(rectangle));
    expect(tapped!.clicked, position);
    expect(added, same(rectangle));
  });

  test('properties go to the polygon', () {
    final rectangle = RectangleState(bounds: tokyo())
      ..fillColor = const Color(0xffff0000)
      ..zIndex = 7
      ..clickable = false;
    final polygon = polygonOf(rectangle);
    expect(polygon.fillColor, const Color(0xffff0000));
    expect(polygon.zIndex, 7);
    expect(polygon.clickable, isFalse);
  });

  test('copy creates another rectangle by default', () {
    final rectangle = RectangleState(bounds: tokyo(), id: 'a');
    final copy = rectangle.copy(fillColor: Color(0xff0000ff));
    expect(copy.id, isNot('a'));
    expect(rectangle.copy(id: 'a').id, 'a');
    expect(copy.fillColor, const Color(0xff0000ff));
  });
}
