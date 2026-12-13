import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flatter_for_maplibre/src/marker/maplibre_marker_overlay_renderer.dart';
import 'package:flatter_for_maplibre/src/maplibre_shape_overlay_renderer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

class _Map extends Fake implements MapLibreMapController {
  final counts = <int>[];
  @override
  Future<void> setGeoJsonSource(
    String sourceId,
    Map<String, dynamic> geojson,
  ) async {
    expect(sourceId, 'markers-source');
    counts.add((geojson['features'] as List).length);
  }
}

MarkerEntity<MapLibreActualMarker> _entity(
  String id, {
  MapLibreActualMarker? marker,
  bool visible = true,
}) => MarkerEntity(
  marker: marker,
  state: MarkerState(id: id, position: const GeoPoint.fromLatLong(0, 0)),
  visible: visible,
);

void main() {
  test('clear the last marker once and skip subsequent empty draws', () async {
    final map = _Map();
    final layer = MarkerLayer(sourceId: 'markers-source', layerId: 'l');
    await layer.draw([], map);
    final pin = _entity('pin', marker: {'id': 'marker-pin'});
    await layer.draw([pin], map);
    expect(layer.wouldSkipDraw([]), isFalse);
    await layer.draw([], map);
    await layer.draw([], map);
    expect(map.counts, [1, 0]);
    expect(layer.wouldSkipDraw([]), isTrue);
  });

  test('hidden and featureless entities are not drawn', () async {
    final map = _Map();
    final layer = MarkerLayer(sourceId: 'markers-source', layerId: 'l');
    final hidden = _entity('a', marker: {'id': 'marker-a'}, visible: false);
    final tiled = _entity('b');
    expect(layer.wouldSkipDraw([hidden, tiled]), isTrue);
    await layer.draw([hidden, tiled], map);
    expect(map.counts, isEmpty);
  });
}
