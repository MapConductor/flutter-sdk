import 'dart:math' as math;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

const location = GeoPoint.fromLatLong(42.355, -71.06);

GeoPoint north(double meters) =>
    Spherical.computeOffset(origin: location, distance: meters, heading: 0);

CircleState circle(String id,
        {double radius = 10,
        GeoPoint center = location,
        double strokeWidth = 1,
        int? zIndex = 0,
        bool clickable = true}) =>
    CircleState(
        id: id,
        center: center,
        radiusMeters: radius,
        strokeWidth: strokeWidth,
        zIndex: zIndex,
        clickable: clickable);

CircleManager<Object> managerWith(List<CircleState> states) {
  final manager = CircleManager<Object>();
  for (final state in states) {
    manager.registerEntity(CircleEntity(circle: Object(), state: state));
  }
  return manager;
}

void main() {
  final camera = MapCameraPosition(position: location, zoom: 16);

  test('radius plus half the stroke determines the hit area', () {
    final manager = managerWith([circle('a', strokeWidth: 10)]);
    final edge =
        10 + 5 * calculateMetersPerPixel(latitude: location.latitude, zoom: 16);
    expect(
        manager.find(north(edge - 0.2), cameraPosition: camera)?.state.id, 'a');
    expect(manager.find(north(edge + 0.2), cameraPosition: camera), isNull);
    expect(manager.find(location, cameraPosition: camera)?.state.id, 'a');
  });

  test('without a camera only radius counts', () {
    final manager = managerWith([circle('a', strokeWidth: 10)]);
    expect(manager.find(north(9.9))?.state.id, 'a');
    expect(manager.find(north(10.1)), isNull);
  });

  test('circle hits do not add finger tolerance', () {
    expect(
        managerWith([circle('a', strokeWidth: 0)])
            .find(north(10.5), cameraPosition: camera),
        isNull);
  });

  test('with equal zIndex the closest center wins', () {
    final a = circle('a', radius: 20, center: north(-5));
    final b = circle('b', radius: 20, center: north(5));
    expect(managerWith([a, b]).find(north(3), cameraPosition: camera)?.state.id,
        'b');
    expect(managerWith([b, a]).find(north(3), cameraPosition: camera)?.state.id,
        'b');
    expect(
        managerWith([a, b]).find(north(-3), cameraPosition: camera)?.state.id,
        'a');
  });

  test('explicit and automatic zIndex take priority over distance', () {
    final near = circle('near', radius: 20, center: north(5));
    final far = circle('far', radius: 20, center: north(-5), zIndex: 1);
    final autoNorth =
        circle('autoNorth', radius: 20, center: north(5), zIndex: null);
    final autoSouth =
        circle('autoSouth', radius: 20, center: north(-5), zIndex: null);
    expect(
        managerWith([near, far])
            .find(north(3), cameraPosition: camera)
            ?.state
            .id,
        'far');
    expect(
        managerWith([autoNorth, autoSouth])
            .find(north(3), cameraPosition: camera)
            ?.state
            .id,
        'autoSouth');
  });

  test('nonclickable circles are skipped', () {
    final top = circle('top', radius: 20, zIndex: 5, clickable: false);
    final under = circle('under', radius: 20);
    expect(
        managerWith([top, under])
            .find(north(1), cameraPosition: camera)
            ?.state
            .id,
        'under');
    expect(managerWith([top]).find(north(1), cameraPosition: camera), isNull);
  });

  test('latitude prefilter agrees with a full scan', () {
    final random = math.Random(42);
    final states = List.generate(
        3000,
        (i) => circle(
              'c$i',
              radius: 1 + random.nextDouble() * 14,
              center: GeoPoint.fromLatLong(
                location.latitude + (random.nextDouble() - 0.5) * 0.01,
                location.longitude + (random.nextDouble() - 0.5) * 0.01,
              ),
            ));
    final manager = managerWith(states);
    for (var i = 0; i < 100; i++) {
      final tap = GeoPoint.fromLatLong(
        location.latitude + (random.nextDouble() - 0.5) * 0.01,
        location.longitude + (random.nextDouble() - 0.5) * 0.01,
      );
      final mpp = calculateMetersPerPixel(latitude: tap.latitude, zoom: 16);
      String? expected;
      var nearest = double.infinity;
      for (final state in states) {
        final distance = Spherical.computeDistanceBetween(state.center, tap);
        if (distance <= state.radiusMeters + mpp * state.strokeWidth / 2 &&
            distance < nearest) {
          nearest = distance;
          expected = state.id;
        }
      }
      expect(manager.find(tap, cameraPosition: camera)?.state.id, expected);
    }
  });
}
