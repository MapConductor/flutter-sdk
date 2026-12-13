part of '../maplibre_shape_overlay_renderer.dart';

/// android-sdk の `MapLibrePolylineLayer.Prop`。
abstract final class MapLibrePolylineLayerProp {
  static const STROKE_COLOR = 'strokeColor';
  static const STROKE_WIDTH = 'strokeWidth';
  static const Z_INDEX = 'zIndex';
}

class MapLibrePolylineLayer {
  MapLibrePolylineLayer({required this.sourceId, required this.layerId});

  final String sourceId;
  final String layerId;

  MapLibreLayer get layer => MapLibreLayer(
    id: layerId,
    sourceId: sourceId,
    properties: const ml.LineLayerProperties(
      lineJoin: 'round',
      lineCap: 'round',
      lineColor: ['get', MapLibrePolylineLayerProp.STROKE_COLOR],
      lineWidth: ['get', MapLibrePolylineLayerProp.STROKE_WIDTH],
    ),
  );

  Future<void> draw(
    List<PolylineEntityInterface<MapLibreActualPolyline>> entities,
    ml.MapLibreMapController map,
  ) => _setGeoJson(map, sourceId, [
    for (final entity in entities) ...?entity.polyline,
  ]);
}
