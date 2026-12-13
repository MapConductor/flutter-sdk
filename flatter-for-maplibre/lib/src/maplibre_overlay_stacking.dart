import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

/// What android-sdk holds as a native `Layer` object. maplibre_gl has no
/// layer objects, so a layer is described here and added with
/// `MapLibreMapController.addLayer`.
class MapLibreLayer {
  const MapLibreLayer({
    required this.id,
    required this.sourceId,
    required this.properties,
    this.filter,
    this.enableInteraction = false,
  });

  final String id;
  final String sourceId;
  final ml.LayerProperties properties;
  final Object? filter;
  final bool enableInteraction;
}

/// オーバーレイの層を帯の順（ラスター < GroundImage < ポリゴン < サークル <
/// ポリライン < マーカー）に並べる。android-sdk の `MapLibreOverlayStacking` と同じ。
abstract final class MapLibreOverlayStacking {
  static final _stacks = Expando<OverlayLayerStack>('MapLibreOverlayStacking');

  static OverlayLayerStack stackOf(ml.MapLibreMapController map) =>
      _stacks[map] ??= OverlayLayerStack();

  static OverlayStackingKey key(OverlayKind kind, [int zIndex = 0]) =>
      OverlayStackingKey(kind: kind, zIndex: zIndex);

  static const _intMin = -2147483648;
  static const _intMax = 2147483647;

  /// マーカーのタイル（ラスター）: マーカーの帯の一番下。
  static final MARKER_TILE = key(OverlayKind.Marker, _intMin);

  /// ポリゴンのタイル（ラスター）: ポリゴンの帯の一番下。
  static final POLYGON_TILE = key(OverlayKind.Polygon, _intMin);

  /// 円のタイル（ラスター）: サークルの帯の一番下。
  static final CIRCLE_TILE = key(OverlayKind.Circle, _intMin);

  /// ポリラインのタイル（ラスター）: ポリラインの帯の一番下。
  static final POLYLINE_TILE = key(OverlayKind.Polyline, _intMin);

  /// ドラッグ中のマーカーの層: マーカーの帯の一番上。
  static final MARKER_DRAG = key(OverlayKind.Marker, _intMax);

  /// [layer] を [key] の位置へ足す。同じ id の層が既にあれば何もしない
  /// （位置を変えたいときは先に [remove] する）。
  static Future<void> add(
    ml.MapLibreMapController map,
    MapLibreLayer layer,
    OverlayStackingKey key,
  ) async {
    final stack = stackOf(map);
    stack.put(layer.id, key);
    final ids = await _layerIds(map);
    if (ids.contains(layer.id)) return;
    var before = stack.beforeId(ids, key);
    if (key.kind == OverlayKind.RasterLayer) {
      final label = await _firstBaseSymbol(map, stack, ids);
      if (label != null &&
          (before == null || ids.indexOf(label) < ids.indexOf(before))) {
        before = label;
      }
    }
    try {
      await _addLayer(map, layer, before);
    } catch (e) {
      if ((await _layerIds(map)).contains(layer.id)) return;
      try {
        await _addLayer(map, layer, null);
      } catch (e2) {
        debugPrint('MapLibre: Failed to add layer: ${layer.id} ($e2)');
      }
    }
  }

  static Future<void> remove(
    ml.MapLibreMapController map,
    String layerId,
  ) async {
    stackOf(map).remove(layerId);
    try {
      await map.removeLayer(layerId);
    } catch (_) {}
  }

  static Future<void> _addLayer(
    ml.MapLibreMapController map,
    MapLibreLayer layer,
    String? belowLayerId,
  ) => map.addLayer(
    layer.sourceId,
    layer.id,
    layer.properties,
    belowLayerId: belowLayerId,
    enableInteraction: layer.enableInteraction,
    filter: layer.filter,
  );

  static Future<List<String>> _layerIds(ml.MapLibreMapController map) async =>
      (await map.getLayerIds()).whereType<String>().toList();

  /// ベースマップのラベル（SDK が足していない最初のシンボル層）。
  static Future<String?> _firstBaseSymbol(
    ml.MapLibreMapController map,
    OverlayLayerStack stack,
    List<String> ids,
  ) async {
    for (final id in ids) {
      if (stack.keyOf(id) != null) continue;
      final properties = await map.getLayerProperties(id);
      if (properties?['type'] == 'symbol') return id;
    }
    return null;
  }
}
