// Runs the shared behaviour vectors of MapConductor/parity against this SDK.
// The same JSON is run by android-sdk-core, ios-sdk-core and js-sdk-core; a
// case that passes here and fails there (or the reverse) is a drift.
//
// The vectors live in the parity submodule of this repository (parity/, next
// to this package). Without it the test is skipped; PARITY_VECTORS points
// elsewhere.

import 'dart:convert';
import 'dart:io';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// Functions the manifest still marks `pending` for flutter. Remove a name when it lands.
const pending = <String>{};

GeoPoint _point(Object? v) {
  final m = v as Map<String, dynamic>;
  return GeoPoint(latitude: (m['latitude'] as num).toDouble(), longitude: (m['longitude'] as num).toDouble());
}

GeoRectBounds _bounds(Object? v) {
  final m = v as Map<String, dynamic>;
  return GeoRectBounds(southWest: _point(m['southWest']), northEast: _point(m['northEast']));
}

List<AttributionRule> _rules(Object? v) => [
      for (final r in (v as List).cast<Map<String, dynamic>>())
        AttributionRule(
          attribution: r['attribution'] as String,
          minZoom: (r['minZoom'] as num?)?.toInt(),
          maxZoom: (r['maxZoom'] as num?)?.toInt(),
          bounds: r['bounds'] == null ? null : _bounds(r['bounds']),
        ),
    ];

MapCameraPosition _camera(Object? v) {
  final m = v as Map<String, dynamic>;
  return MapCameraPosition(
    position: _point(m['position']),
    zoom: (m['zoom'] as num).toDouble(),
    visibleRegion: m['visibleBounds'] == null ? null : VisibleRegion(bounds: _bounds(m['visibleBounds'])),
  );
}

List<RasterLayerState> _rasterLayers(Object? v) => [
      for (final layer in (v as List).cast<Map<String, dynamic>>())
        RasterLayerState(
          visible: layer['visible'] as bool,
          source: switch ((layer['source'] as Map<String, dynamic>)['type']) {
            'UrlTemplate' => UrlTemplate(
                template: layer['source']['template'] as String,
                minZoom: (layer['source']['minZoom'] as num?)?.toInt(),
                maxZoom: (layer['source']['maxZoom'] as num?)?.toInt(),
                attributionRules: _rules(layer['source']['attributionRules'] ?? const []),
              ),
            'TileJson' => TileJson(url: layer['source']['url'] as String),
            final type => throw StateError('unknown source type $type'),
          },
        ),
    ];

final adapters = <String, Object? Function(Map<String, dynamic>)>{
  'resolveAttributionRules': (i) => resolveAttributionRules(_rules(i['rules']), _camera(i['camera'])),
  'resolveMapAttributions': (i) =>
      resolveMapAttributions(_rules(i['designRules']), _rasterLayers(i['rasterLayers']), _camera(i['camera'])),
};

void main() {
  final dir = Directory(Platform.environment['PARITY_VECTORS'] ?? '../parity/vectors');
  if (!dir.existsSync()) {
    test('parity vectors', () {}, skip: 'no vectors at ${dir.absolute.path}');
    return;
  }
  final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    final cases = (jsonDecode(file.readAsStringSync()) as Map<String, dynamic>)['cases'] as List;
    for (final c in cases.cast<Map<String, dynamic>>()) {
      final name = '${file.uri.pathSegments.last}: ${c['id']}';
      final fn = c['fn'] as String;
      final run = adapters[fn];
      if (run == null) {
        test(name, () => fail('no adapter for $fn: add one, or list it as pending'),
            skip: pending.contains(fn) ? '$fn is pending on flutter (parity manifest)' : false);
        continue;
      }
      test(name, () => expect(run(c['input'] as Map<String, dynamic>), equals(c['expected'])));
    }
  }
}
