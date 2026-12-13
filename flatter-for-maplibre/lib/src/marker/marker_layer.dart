part of 'maplibre_marker_overlay_renderer.dart';

class MarkerLayer {
  MarkerLayer({required this.sourceId, required this.layerId});

  final String sourceId;
  final String layerId;

  /// Interactive so that maplibre_gl reports feature drags on it.
  MapLibreLayer get layer => MapLibreLayer(
    id: layerId,
    sourceId: sourceId,
    properties: const ml.SymbolLayerProperties(
      iconImage: ['get', MapLibreMarkerOverlayRendererProp.ICON_ID],
      iconAllowOverlap: true,
      iconIgnorePlacement: true,
      symbolSortKey: ['get', MapLibreMarkerOverlayRendererProp.Z_INDEX],
      iconAnchor: MapLibreMarkerOverlayRendererIconAnchor.TOP_LEFT,
      iconTranslateAnchor: MapLibreMarkerOverlayRendererIconTranslateAnchor.MAP,
      // Each feature always carries icon-offset in properties; use it directly
      iconOffset: ['get', MapLibreMarkerOverlayRendererProp.ICON_ANCHOR],
    ),
    enableInteraction: true,
  );

  // The source starts out empty, so the first draw() call has nothing to clear.
  bool _lastDrawnEmpty = true;

  /// Whether draw() would have nothing to do for this set of entities.
  bool wouldSkipDraw(List<MarkerEntityInterface<MapLibreActualMarker>> entities) =>
      _lastDrawnEmpty &&
      !entities.any((entity) => entity.visible && entity.marker != null);

  Future<void> draw(
    List<MarkerEntityInterface<MapLibreActualMarker>> entities,
    ml.MapLibreMapController map,
  ) async {
    final features = [
      for (final entity in entities)
        if (entity.visible && entity.marker != null) entity.marker!,
    ];
    // Writing the source re-tiles it even when nothing changed; skip
    // empty-to-empty writes.
    if (features.isEmpty && _lastDrawnEmpty) return;
    try {
      await map.setGeoJsonSource(sourceId, mapLibreFeatures(features));
      _lastDrawnEmpty = features.isEmpty;
    } catch (_) {
      // The source is not on the style yet; the next style load draws again.
    }
  }

  /// A new style starts with an empty source.
  void resetStyle() => _lastDrawnEmpty = true;
}
