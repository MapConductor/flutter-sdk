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

import 'dart:async';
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


Offset _offset(Object? v) {
  final m = v as Map<String, dynamic>;
  return Offset((m['x'] as num).toDouble(), (m['y'] as num).toDouble());
}

Size _size(Object? v) {
  final m = v as Map<String, dynamic>;
  return Size((m['width'] as num).toDouble(), (m['height'] as num).toDouble());
}

/// A clock that only moves when a step says so (from 10000 ms, as the
/// vectors' fill-expected), running the timers that come due in order.
class _ManualClock {
  int now = 10000;
  final _timers = <_ManualTimer>[];

  Timer schedule(Duration delay, void Function() callback) {
    final timer = _ManualTimer(this, now + delay.inMilliseconds, callback);
    _timers.add(timer);
    return timer;
  }

  void advance(int ms) {
    final until = now + ms;
    while (true) {
      final due = _timers.where((t) => t.dueAt <= until).toList()
        ..sort((a, b) => a.dueAt.compareTo(b.dueAt));
      if (due.isEmpty) break;
      final next = due.first;
      _timers.remove(next);
      if (next.dueAt > now) now = next.dueAt;
      next.fire();
    }
    now = until;
  }
}

class _ManualTimer implements Timer {
  _ManualTimer(this.clock, this.dueAt, this.callback);

  final _ManualClock clock;
  final int dueAt;
  final void Function() callback;
  bool _active = true;

  void fire() {
    if (!_active) return;
    _active = false;
    callback();
  }

  @override
  void cancel() {
    _active = false;
    clock._timers.remove(this);
  }

  @override
  bool get isActive => _active;

  @override
  int get tick => 0;
}

/// The vector's steps against the tracker, as a collection drives it.
List<String> _addProgress(Map<String, dynamic> input) {
  final clock = _ManualClock();
  final calls = <String>[];
  final tracker = AddProgressTracker(now: () => clock.now, timer: clock.schedule)
    ..onAddStart = ((total) => calls.add('start $total'))
    ..onAddProgress = ((added, total) => calls.add('progress $added/$total'))
    ..onAddEnd = ((total) => calls.add('end $total'));
  final objects = <String, CircleState>{};
  var lastIds = <String>{};
  for (final step in (input['steps'] as List).cast<Map<String, dynamic>>()) {
    if (step.containsKey('set')) {
      final list = [
        for (final s in (step['set'] as List).cast<Map<String, dynamic>>())
          objects.putIfAbsent(
            s['ref'] as String,
            () => CircleState(
                center: const GeoPoint.fromLatLong(0, 0),
                radiusMeters: 1,
                id: s['id'] as String),
          ),
      ];
      final ids = {for (final s in list) s.id};
      tracker.track(list, ids, tracker.newStates(list, lastIds, wanted: true));
      lastIds = ids;
    } else if (step.containsKey('arrived')) {
      tracker.arrived([
        for (final ref in (step['arrived'] as List).cast<String>()) objects[ref]!,
      ]);
    } else if (step.containsKey('drawing')) {
      tracker.drawingChanged(step['drawing'] as bool);
    } else if (step.containsKey('advance')) {
      clock.advance((step['advance'] as num).toInt());
    } else {
      throw StateError('unknown step $step');
    }
  }
  tracker.dispose();
  return calls;
}

/// The vector's lists through OwnedOverlays into a map standing for the map's
/// collector, with `others` there from other overlays. A state's `value` is a
/// circle's radius, which syncCircleState copies.
List<Map<String, Object?>> _ownedOverlays(Map<String, dynamic> input) {
  final objects = <String, CircleState>{};
  final refs = Map<CircleState, String>.identity();
  CircleState object(Map<String, dynamic> s) {
    final ref = s['ref'] as String;
    return objects.putIfAbsent(ref, () {
      final o = CircleState(
          center: const GeoPoint.fromLatLong(0, 0),
          radiusMeters: (s['value'] as num).toDouble(),
          id: s['id'] as String);
      refs[o] = ref;
      return o;
    });
  }

  final held = <String, CircleState>{};
  for (final s in ((input['others'] as List?) ?? const []).cast<Map<String, dynamic>>()) {
    final o = object(s);
    held[o.id] = o;
  }
  final owned = OwnedOverlays<CircleState>(syncCircleState);
  return [
    for (final step in (input['steps'] as List).cast<Map<String, dynamic>>())
      () {
        var added = <CircleState>[];
        var removedIds = <String>[];
        if (step.containsKey('clear')) {
          removedIds = owned.clear().toList();
        } else {
          final change = owned.set([
            for (final s in (step['set'] as List).cast<Map<String, dynamic>>()) object(s),
          ]);
          added = change.added;
          removedIds = change.removedIds;
        }
        for (final id in removedIds) {
          held.remove(id);
        }
        for (final s in added) {
          held[s.id] = s;
        }
        return <String, Object?>{
          'added': [for (final s in added) refs[s]],
          'removedIds': removedIds..sort(),
          'holds': {
            for (final e in held.entries)
              e.key: {'ref': refs[e.value], 'value': e.value.radiusMeters},
          },
        };
      }(),
  ];
}

final adapters = <String, Object? Function(Map<String, dynamic>)>{
  'resolveAttributionRules': (i) => resolveAttributionRules(_rules(i['rules']), _camera(i['camera'])),
  'AddProgressTracker': _addProgress,
  'OwnedOverlays': _ownedOverlays,
  'infoBubbleOffset': (i) {
    final p = infoBubbleOffset(
      position: _offset(i['position']),
      iconSize: _size(i['iconSize']),
      iconAnchor: _offset(i['iconAnchor']),
      infoAnchor: _offset(i['infoAnchor']),
      tailOffset: _offset(i['tailOffset']),
      bubbleSize: _size(i['bubbleSize']),
    );
    return {'x': p.dx, 'y': p.dy};
  },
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
