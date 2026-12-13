part of '../maplibre_shape_overlay_renderer.dart';

/// android-sdk の `MapLibreCircleLayer.Prop`。
abstract final class MapLibreCircleLayerProp {
  static const FILL_COLOR = 'fillColor';
  static const STROKE_COLOR = 'strokeColor';
  static const STROKE_WIDTH = 'strokeWidth';
  static const Z_INDEX = 'zIndex';
}

/// 円を「塗り（FillLayer）＋枠線（LineLayer）」で描画するレイヤ。
/// コア共通の circleToRing が生成するポリゴンを描く（geodesic な円を表現するため）。
class MapLibreCircleLayer {
  MapLibreCircleLayer({required this.sourceId, required this.layerId});

  final String sourceId;
  final String layerId;
  String get strokeLayerId => '$layerId-stroke';

  /// 塗りレイヤ。レイヤ順序の互換のため id は layerId を引き継ぐ。
  MapLibreLayer get layer => MapLibreLayer(
    id: layerId,
    sourceId: sourceId,
    properties: const ml.FillLayerProperties(
      fillColor: ['get', MapLibreCircleLayerProp.FILL_COLOR],
      fillSortKey: ['get', MapLibreCircleLayerProp.Z_INDEX],
    ),
  );

  MapLibreLayer get strokeLayer => MapLibreLayer(
    id: strokeLayerId,
    sourceId: sourceId,
    properties: const ml.LineLayerProperties(
      lineJoin: 'round',
      lineCap: 'round',
      lineColor: ['get', MapLibreCircleLayerProp.STROKE_COLOR],
      lineWidth: ['get', MapLibreCircleLayerProp.STROKE_WIDTH],
      lineSortKey: ['get', MapLibreCircleLayerProp.Z_INDEX],
    ),
  );

  Future<void> draw(
    List<CircleEntityInterface<MapLibreActualCircle>> entities,
    ml.MapLibreMapController map,
  ) => _setGeoJson(map, sourceId, [
    for (final entity in entities)
      if (entity.circle case final circle?) circle,
  ]);
}
