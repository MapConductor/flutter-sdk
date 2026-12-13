import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const building = [
    GeoPoint.fromLatLong(42.3550, -71.0600),
    GeoPoint.fromLatLong(42.3550, -71.0599),
    GeoPoint.fromLatLong(42.3551, -71.0599),
    GeoPoint.fromLatLong(42.3551, -71.0600),
    GeoPoint.fromLatLong(42.3550, -71.0600),
  ];
  PolygonManager<Object> managerWith(List<PolygonState> states) {
    final manager = PolygonManager<Object>();
    for (final state in states) {
      manager.registerEntity(PolygonEntity(polygon: Object(), state: state));
    }
    return manager;
  }

  test('a tap 50 m from the building misses', () {
    final manager = managerWith([PolygonState(points: building, id: 'small')]);
    expect(
        manager.find(const GeoPoint.fromLatLong(42.35505, -71.0593)), isNull);
    expect(
        manager.find(const GeoPoint.fromLatLong(42.3556, -71.05995)), isNull);
  });

  test('interior and edge hit, 0.6 m outside misses', () {
    final manager = managerWith([PolygonState(points: building, id: 'small')]);
    expect(
        manager.find(const GeoPoint.fromLatLong(42.35505, -71.05995))!.state.id,
        'small');
    expect(
        manager.find(const GeoPoint.fromLatLong(42.3550, -71.05995))!.state.id,
        'small');
    expect(
        manager.find(const GeoPoint.fromLatLong(42.354995, -71.05995)), isNull);
  });

  test('the tapped building wins over its neighbour', () {
    final west =
        building.map((p) => p.copy(longitude: p.longitude - 0.00025)).toList();
    final manager = managerWith([
      PolygonState(points: west, id: 'west'),
      PolygonState(points: building, id: 'tapped'),
    ]);
    expect(
        manager.find(const GeoPoint.fromLatLong(42.35505, -71.05995))!.state.id,
        'tapped');
  });

  test('holes and nonclickable polygons let hits through', () {
    final outer = [
      for (final (lat, lng) in [
        (0.0, 179.0),
        (0.0, -179.0),
        (2.0, -179.0),
        (2.0, 179.0)
      ])
        GeoPoint.fromLatLong(lat, lng)
    ];
    final hole = [
      for (final (lat, lng) in [
        (0.5, 179.5),
        (0.5, -179.5),
        (1.5, -179.5),
        (1.5, 179.5)
      ])
        GeoPoint.fromLatLong(lat, lng)
    ];
    final manager = managerWith([
      PolygonState(points: outer, id: 'bottom'),
      PolygonState(points: outer, holes: [hole], zIndex: 1, id: 'hole'),
      PolygonState(points: outer, zIndex: 2, id: 'disabled', clickable: false),
    ]);
    expect(
        manager.find(const GeoPoint.fromLatLong(1, 180))!.state.id, 'bottom');
    expect(
        manager.find(const GeoPoint.fromLatLong(0.25, 180))!.state.id, 'hole');
  });
}
