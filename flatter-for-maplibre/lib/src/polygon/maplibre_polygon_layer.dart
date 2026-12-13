part of '../maplibre_shape_overlay_renderer.dart';

/// android-sdk の `MapLibrePolygonLayer.Prop`。
abstract final class MapLibrePolygonLayerProp {
  static const FILL_COLOR = 'fillColor';
  static const Z_INDEX = 'zIndex';
}

class MapLibrePolygonLayer {
  MapLibrePolygonLayer({required this.sourceId, required this.layerId});

  final String sourceId;
  final String layerId;

  MapLibreLayer get layer => MapLibreLayer(
    id: layerId,
    sourceId: sourceId,
    properties: const ml.FillLayerProperties(
      fillColor: ['get', MapLibrePolygonLayerProp.FILL_COLOR],
    ),
  );

  Future<void> draw(
    List<PolygonEntityInterface<MapLibreActualPolygon>> entities,
    ml.MapLibreMapController map,
  ) {
    final sorted = [...entities]
      ..sort((a, b) => a.state.zIndex.compareTo(b.state.zIndex));
    return _setGeoJson(map, sourceId, [
      for (final entity in sorted) ...?entity.polygon,
    ]);
  }
}
