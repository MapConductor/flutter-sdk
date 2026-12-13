part of '../maplibre_shape_overlay_renderer.dart';

class MapLibrePolylineOverlayRenderer
    extends AbstractPolylineOverlayRenderer<MapLibreActualPolyline> {
  MapLibrePolylineOverlayRenderer({
    required this.layer,
    required this.polylineManager,
    required this.holder,
  });

  final MapLibrePolylineLayer layer;
  final PolylineManagerInterface<MapLibreActualPolyline> polylineManager;
  final MapLibreMapViewHolderInterface holder;

  static int _resolveZIndex(PolylineState state) {
    final extra = state.extra;
    return state.zIndex != 0 ? state.zIndex : (extra is int ? extra : 0);
  }

  @override
  MapLibreActualPolyline? createPolyline(PolylineState state) =>
      createMapLibreLines(
        id: state.id,
        points: state.points,
        geodesic: state.geodesic,
        strokeColor: state.strokeColor,
        strokeWidth: state.strokeWidth,
        zIndex: _resolveZIndex(state),
      );

  @override
  MapLibreActualPolyline updatePolylineProperties(
    MapLibreActualPolyline? polyline,
    PolylineEntityInterface<MapLibreActualPolyline> current,
    PolylineEntityInterface<MapLibreActualPolyline> prev,
  ) =>
      // Recreate features to apply updated properties
      createMapLibreLines(
        id: current.state.id,
        points: current.state.points,
        geodesic: current.state.geodesic,
        strokeColor: current.state.strokeColor,
        strokeWidth: current.state.strokeWidth,
        zIndex: _resolveZIndex(current.state),
      );

  @override
  void removePolyline(PolylineEntityInterface<MapLibreActualPolyline> entity) {
    // onPostProcess で残りを描き直す
  }

  @override
  Future<void> onPostProcess() => redraw();

  Future<void> redraw() async {
    if (!holder.styleLoaded) return;
    final entities = polylineManager
        .allEntities()
        .where((entity) => entity.polyline != null)
        .toList();
    await layer.draw(entities, holder.map);
  }
}
