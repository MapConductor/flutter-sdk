import 'dart:math' as math;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

const _lat = 42.3550;
double _north(double meters) => meters / 111320;
GeoPoint _tap(double meters) =>
    GeoPoint.fromLatLong(_lat + _north(meters), -71.0600);

PolylineState line(String id,
        {double offset = 0, double width = 1, bool clickable = true}) =>
    PolylineState(points: [
      GeoPoint.fromLatLong(_lat + _north(offset), -71.0610),
      GeoPoint.fromLatLong(_lat + _north(offset), -71.0590),
    ], id: id, strokeWidth: width, clickable: clickable);

PolylineManager<Object> managerWith(List<PolylineState> states) {
  final manager = PolylineManager<Object>();
  for (final state in states) {
    manager.registerEntity(PolylineEntity(polyline: Object(), state: state));
  }
  return manager;
}

void main() {
  final camera = MapCameraPosition(
      position: const GeoPoint.fromLatLong(_lat, -71.06), zoom: 16);
  String? hit(List<PolylineState> states, double meters) => managerWith(states)
      .find(_tap(meters), cameraPosition: camera)
      ?.entity
      .state
      .id;

  test('stroke width extends the hit area', () {
    final wide = line('wide', width: 10);
    expect(hit([wide], 30), 'wide');
    expect(hit([line('thin')], 30), isNull);
    final edge = 19 * calculateMetersPerPixel(latitude: _lat, zoom: 16);
    expect(hit([wide], edge - 1), 'wide');
    expect(hit([wide], edge + 1), isNull);
  });

  test('hit reports the closest point on the line', () {
    final hit = managerWith([line('a', width: 4)])
        .find(_tap(10), cameraPosition: camera)!;
    expect(hit.closestPoint.latitude, closeTo(_lat, 1e-7));
    expect(hit.closestPoint.longitude, closeTo(-71.06, 1e-7));
  });

  test('the nearest line wins', () {
    final states = [
      line('south', width: 6),
      line('north', offset: 20, width: 2)
    ];
    expect(hit(states, 15), 'north');
    expect(hit(states, 5), 'south');
  });

  test('a nonclickable line allows taps through', () {
    final over = line('over', offset: 2, clickable: false);
    expect(hit([line('under'), over], 2), 'under');
    expect(hit([over], 2), isNull);
  });

  test('bounding-box filtering agrees with testing every segment', () {
    final random = math.Random(7);
    double between(double limit) => (random.nextDouble() * 2 - 1) * limit;
    final states = List.generate(300, (i) {
      final latitude = _lat + between(0.01);
      final longitude = -71.06 + between(0.01);
      return PolylineState(
        id: 'l$i',
        strokeWidth: (1 + random.nextInt(7)).toDouble(),
        points: List.generate(
            2 + random.nextInt(4),
            (_) => GeoPoint.fromLatLong(
                latitude + between(0.001), longitude + between(0.001))),
      );
    });
    final manager = managerWith(states);
    var hits = 0;
    for (var i = 0; i < 400; i++) {
      final tap =
          GeoPoint.fromLatLong(_lat + between(0.011), -71.06 + between(0.011));
      final mpp =
          calculateMetersPerPixel(latitude: tap.latitude, zoom: camera.zoom);
      String? expected;
      var distance = double.infinity;
      for (final state in states) {
        for (var j = 1; j < state.points.length; j++) {
          final candidate = Planar.pointOnLineOrNull(
              from: state.points[j - 1],
              to: state.points[j],
              position: tap,
              thresholdMeters: mpp * (14 + state.strokeWidth / 2));
          if (candidate != null && candidate.$2 < distance) {
            distance = candidate.$2;
            expected = state.id;
          }
        }
      }
      expect(
          manager.find(tap, cameraPosition: camera)?.entity.state.id, expected);
      if (expected != null) hits++;
    }
    expect(hits, inInclusiveRange(40, 360));
  });
}
