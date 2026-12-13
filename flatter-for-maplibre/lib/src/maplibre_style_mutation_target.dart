import 'dart:async';
import 'dart:convert';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

/// Bridges the core's synchronous mutation contract to the plugin's ordered
/// asynchronous style calls.
class MapLibreStyleMutationTarget extends StyleMutationTarget {
  MapLibreStyleMutationTarget(this.map, {this.onError});

  final ml.MapLibreMapController map;
  final void Function(Object, StackTrace)? onError;
  final _layers = <String>{};
  Future<void> _pending = Future.value();
  bool _ready = false;

  @override
  bool get isReady => _ready;
  @override
  bool hasLayer(String layerId) => _layers.contains(layerId);

  Future<void> prepare() async {
    await flush();
    final ids = await map.getLayerIds();
    _layers
      ..clear()
      ..addAll(ids.whereType<String>());
    _ready = true;
  }

  // The store replays active mutations once the replacement style is ready.
  void invalidate() {
    _ready = false;
    _layers.clear();
  }

  Future<void> flush() => _pending;

  void _queue(Future<void> Function() call) {
    _pending = _pending
        .then<void>((_) async {
          if (_ready) await call();
        })
        .catchError((Object error, StackTrace trace) {
          if (!_ready) return;
          final handler = onError;
          if (handler != null) {
            handler(error, trace);
          } else {
            Zone.current.handleUncaughtError(error, trace);
          }
        });
  }

  @override
  void setPaint(String layerId, String key, String valueJson) {
    final value = jsonDecode(valueJson);
    _queue(() => map.setLayerProperties(layerId, _RawProperties({key: value})));
  }

  @override
  void setLayout(String layerId, String key, String valueJson) =>
      setPaint(layerId, key, valueJson);

  @override
  void setFilter(String layerId, String filterJson) {
    final value = jsonDecode(filterJson);
    _queue(
      () => value == null
          ? map.removeLayerFilter(layerId)
          : map.setLayerFilter(layerId, value),
    );
  }

  @override
  void setZoomRange(String layerId, double minZoom, double maxZoom) =>
      _queue(() => map.setLayerZoomRange(layerId, minZoom, maxZoom));

  @override
  void addLayer(String layerId, String layerJson, String? beforeId) {
    final spec = jsonDecode(layerJson) as Map<String, dynamic>;
    final values = <String, dynamic>{
      ...?spec['paint'] as Map<String, dynamic>?,
      ...?spec['layout'] as Map<String, dynamic>?,
    };
    final properties = switch (spec['type']) {
      'background' => ml.BackgroundLayerProperties.fromJson(values),
      'circle' => ml.CircleLayerProperties.fromJson(values),
      'fill' => ml.FillLayerProperties.fromJson(values),
      'fill-extrusion' => ml.FillExtrusionLayerProperties.fromJson(values),
      'heatmap' => ml.HeatmapLayerProperties.fromJson(values),
      'hillshade' => ml.HillshadeLayerProperties.fromJson(values),
      'line' => ml.LineLayerProperties.fromJson(values),
      'raster' => ml.RasterLayerProperties.fromJson(values),
      'symbol' => ml.SymbolLayerProperties.fromJson(values),
      _ => throw UnsupportedError(
        'Unsupported MapLibre style layer: ${spec['type']}',
      ),
    };
    final sourceId = spec['source'] as String?;
    if (sourceId == null && properties is! ml.BackgroundLayerProperties) {
      throw ArgumentError('A source ID is required for layer $layerId');
    }
    _queue(() async {
      try {
        await map.addLayer(
          sourceId ?? '',
          layerId,
          properties,
          belowLayerId: beforeId,
          enableInteraction: false,
          sourceLayer: spec['source-layer'] as String?,
          filter: spec['filter'],
          minzoom: (spec['minzoom'] as num?)?.toDouble(),
          maxzoom: (spec['maxzoom'] as num?)?.toDouble(),
        );
      } catch (_) {
        _layers.remove(layerId);
        rethrow;
      }
    });
    _layers.add(layerId);
  }

  @override
  void removeLayer(String layerId) {
    if (_layers.remove(layerId)) _queue(() => map.removeLayer(layerId));
  }
}

class _RawProperties implements ml.LayerProperties {
  const _RawProperties(this.values);
  final Map<String, dynamic> values;
  @override
  Map<String, dynamic> toJson({bool skipNulls = true}) => values;
}
