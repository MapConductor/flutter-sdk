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

void main() {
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
