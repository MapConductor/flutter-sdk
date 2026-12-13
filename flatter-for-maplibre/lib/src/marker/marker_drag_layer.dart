part of 'maplibre_marker_overlay_renderer.dart';

/// ドラッグ中のマーカーだけを載せる層。
class MarkerDragLayer extends MarkerLayer {
  MarkerDragLayer({required super.sourceId, required super.layerId});

  MarkerEntityInterface<MapLibreActualMarker>? selected;

  @override
  MapLibreLayer get layer {
    final base = super.layer;
    return MapLibreLayer(
      id: base.id,
      sourceId: base.sourceId,
      properties: base.properties,
    );
  }

  void updatePosition(GeoPoint geoPoint) {
    selected?.state.position = geoPoint;
  }

  Future<void> drawSelected(ml.MapLibreMapController map) async {
    final entity = selected;
    final marker = entity?.marker;
    final features = <MapLibreActualMarker>[];
    if (entity != null && marker != null) {
      final feature = mapLibreFeature(
        marker['id']! as String,
        'Point',
        coordinatesOf(entity.state.position),
        Map<String, Object>.from(marker['properties']! as Map),
      );
      entity.marker = feature;
      features.add(feature);
    }
    try {
      await map.setGeoJsonSource(sourceId, mapLibreFeatures(features));
    } catch (_) {}
  }
}
