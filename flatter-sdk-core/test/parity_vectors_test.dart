// Runs the shared behaviour vectors of MapConductor/parity against this SDK.
// The same JSON is run by android-sdk-core, ios-sdk-core and js-sdk-core; a
// case that passes here and fails there (or the reverse) is a drift.
//
// The vectors and the manifest live in the parity submodule of this repository
// (parity/, next to this package). Without it the test is skipped; PARITY_DIR
// points elsewhere.
//
// Which cases run is the manifest's call, not this file's: a case whose unit
// is `pending` for flutter, or `"behaviour": "pending"`, is skipped and
// reported; every other case must pass, and one without an adapter fails.

import 'dart:convert';
import 'dart:io';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter_test/flutter_test.dart';

const platform = 'flutter';

/// unit name -> why its cases are skipped on this platform (absent: they must pass).
Map<String, String> pendingUnits(Directory dir) {
  final pending = <String, String>{};
  for (final file in dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json'))) {
    final units = (jsonDecode(file.readAsStringSync()) as Map<String, dynamic>)['units'] as List;
    for (final unit in units.cast<Map<String, dynamic>>()) {
      final entry = unit[platform] as Map<String, dynamic>?;
      if (entry == null) continue;
      final name = unit['name'] as String;
      if (entry['status'] == 'pending') {
        pending[name] = 'pending on $platform: ${entry['note'] ?? ''}';
      } else if (entry['behaviour'] == 'pending') {
        pending[name] = 'behaviour pending on $platform: ${entry['behaviourNote'] ?? ''}';
      }
    }
  }
  return pending;
}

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
  final parity = Directory(Platform.environment['PARITY_DIR'] ?? '../parity');
  final dir = Directory('${parity.path}/vectors');
  if (!dir.existsSync()) {
    test('parity vectors', () {}, skip: 'no parity at ${parity.absolute.path}');
    return;
  }
  final pending = pendingUnits(Directory('${parity.path}/manifest'));
  final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  for (final file in files) {
    final cases = (jsonDecode(file.readAsStringSync()) as Map<String, dynamic>)['cases'] as List;
    for (final c in cases.cast<Map<String, dynamic>>()) {
      final name = '${file.uri.pathSegments.last}: ${c['id']}';
      final fn = c['fn'] as String;
      final why = pending[fn];
      if (why != null) {
        test(name, () {}, skip: '$fn $why');
        continue;
      }
      final run = adapters[fn];
      if (run == null) {
        test(name, () => fail('$fn is ok on $platform in the parity manifest, but this runner has no adapter for it'));
        continue;
      }
      test(name, () => expect(run(c['input'] as Map<String, dynamic>), equals(c['expected'])));
    }
  }
}
