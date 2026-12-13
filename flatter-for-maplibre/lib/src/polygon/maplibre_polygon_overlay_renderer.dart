part of '../maplibre_shape_overlay_renderer.dart';

/// GeoJSON の穴付きポリゴンで描く（タイルによるマスクではない）。
class MapLibrePolygonOverlayRenderer
    extends AbstractPolygonOverlayRenderer<MapLibreActualPolygon> {
  MapLibrePolygonOverlayRenderer({
    required this.layer,
    required this.polygonManager,
    required this.holder,
  });

  final MapLibrePolygonLayer layer;
  final PolygonManagerInterface<MapLibreActualPolygon> polygonManager;
  final MapLibreMapViewHolderInterface holder;

  // 消えた分を除いた残りで描き直す。コントローラはこの呼び出しの後で polygonManager から外す。
  @override
  Future<void> onRemove(
    List<PolygonEntityInterface<MapLibreActualPolygon>> data,
  ) async {
    if (!holder.styleLoaded) return;
    await layer.draw(_getRemainingPolygonEntities(data), holder.map);
  }

  /// Draws every polygon into the current style again; for after a style load.
  Future<void> redraw() async {
    if (!holder.styleLoaded) return;
    await layer.draw(_getAllPolygonEntities(), holder.map);
  }

  @override
  Future<void> onPostProcess() => redraw();

  @override
  void removePolygon(PolygonEntityInterface<MapLibreActualPolygon> entity) {
    // onPostProcess で全ポリゴンを描き直す
  }

  @override
  MapLibreActualPolygon? createPolygon(PolygonState state) {
    final resolved = state.holes.length > 1 ? state.unionHoles() : state;
    final features = createMapLibrePolygons(
      id: resolved.id,
      points: resolved.points,
      holes: resolved.holes,
      geodesic: resolved.geodesic,
      fillColor: resolved.fillColor,
      zIndex: resolved.zIndex,
    );
    if (features.isEmpty) return null;
    return features;
  }

  @override
  MapLibreActualPolygon? updatePolygonProperties(
    MapLibreActualPolygon? polygon,
    PolygonEntityInterface<MapLibreActualPolygon> current,
    PolygonEntityInterface<MapLibreActualPolygon> prev,
  ) {
    if (polygon == null || current.fingerPrint != prev.fingerPrint) {
      return createPolygon(current.state);
    }
    return polygon;
  }

  // Polygons drawn as tiles stay in the manager, for taps, with no features.
  List<PolygonEntityInterface<MapLibreActualPolygon>> _getAllPolygonEntities() =>
      polygonManager.allEntities().where((e) => e.polygon != null).toList();

  List<PolygonEntityInterface<MapLibreActualPolygon>>
  _getRemainingPolygonEntities(
    List<PolygonEntityInterface<MapLibreActualPolygon>> removed,
  ) {
    final removedIds = {for (final entity in removed) entity.state.id};
    return _getAllPolygonEntities()
        .where((entity) => !removedIds.contains(entity.state.id))
        .toList();
  }
}
