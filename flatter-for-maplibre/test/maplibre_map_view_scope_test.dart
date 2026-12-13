import 'package:flatter_for_maplibre/flatter_for_maplibre.dart';
import 'package:flutter_test/flutter_test.dart';

class _Recorder implements MapLibreViewController {
  final layers = <Symbol, List<Object>>{};
  @override
  dynamic noSuchMethod(Invocation invocation) {
    layers[invocation.memberName] =
        invocation.positionalArguments.single as List<Object>;
    return Future<void>.value();
  }
}

class _Line extends MapContentContribution {
  const _Line(this.line);
  final PolylineState line;
  @override
  MapContentEffect createEffect(MapContentContext context) => _LineEffect();
}

class _LineEffect extends MapContentEffect {
  PolylineState? line;
  bool disposed = false;
  @override
  void update(_Line contribution) => line = contribution.line;
  @override
  void emit(MapViewScope scope) => scope.polyline(line!);
  @override
  void dispose() => disposed = true;
}

class _Base extends BaseMapViewController {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  test('contributions reach the snapshot through the content host', () async {
    final line = PolylineState(
      id: 'leg',
      points: const [GeoPoint.fromLatLong(0, 0), GeoPoint.fromLatLong(1, 1)],
    );
    final recorder = _Recorder();
    final host = MapContentHost(
      controller: _Base(),
      serviceRegistry: EmptyMapServiceRegistry,
      recompose: () async {},
    );
    await (MapLibreMapViewScope()..contribute(_Line(line))).apply(
      recorder,
      host: host,
    );
    expect(recorder.layers[#compositionPolylines], [line]);
    expect(host.identities, hasLength(1));
    await MapLibreMapViewScope().apply(recorder, host: host);
    expect(recorder.layers[#compositionPolylines], isEmpty);
    expect(host.identities, isEmpty);
  });

  test(
    'scope combines individual and bulk declarations and clears omitted overlays',
    () async {
      const point = GeoPoint.fromLatLong(35, 139);
      final a = MarkerState(id: 'a', position: point);
      final b = MarkerState(id: 'b', position: point);
      final recorder = _Recorder();
      final scope = MapLibreMapViewScope()
        ..marker(a)
        ..markers([b]);
      await scope.apply(recorder);
      expect(recorder.layers[#compositionMarkers], [a, b]);
      expect(
        recorder.layers.keys,
        unorderedEquals([
          #compositionMarkers,
          #compositionPolylines,
          #compositionCircles,
          #compositionGroundImages,
          #compositionRasterLayers,
          #compositionPolygons,
        ]),
      );
      await MapLibreMapViewScope().apply(recorder);
      expect(recorder.layers.values, everyElement(isEmpty));
    },
  );
}
