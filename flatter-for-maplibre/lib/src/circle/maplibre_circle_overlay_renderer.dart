part of '../maplibre_shape_overlay_renderer.dart';

class MapLibreCircleOverlayRenderer
    extends AbstractCircleOverlayRenderer<MapLibreActualCircle> {
  MapLibreCircleOverlayRenderer({
    required this.layer,
    required this.circleManager,
    required this.holder,
  });

  final MapLibreCircleLayer layer;
  final CircleManagerInterface<MapLibreActualCircle> circleManager;
  final MapLibreMapViewHolderInterface holder;

  @override
  MapLibreActualCircle? createCircle(CircleState state) => _buildFeature(state);

  @override
  MapLibreActualCircle? updateCircleProperties(
    MapLibreActualCircle? circle,
    CircleEntityInterface<MapLibreActualCircle> current,
    CircleEntityInterface<MapLibreActualCircle> prev,
  ) => _buildFeature(current.state);

  @override
  void removeCircle(CircleEntityInterface<MapLibreActualCircle> entity) {
    // Remove by redrawing remaining; nothing to do here
  }

  @override
  Future<void> onPostProcess() => redraw();

  /// Reapply the current composition after a MapLibre style is created or replaced.
  Future<void> redraw() async {
    if (!holder.styleLoaded) return;
    final circles = circleManager
        .nativeEntities()
        .where((entity) => entity.circle != null)
        .toList();
    await layer.draw(circles, holder.map);
  }

  /// コア共通の circleToRing でリングを生成する。unwrap 済みなので ±180 を跨ぐ円も
  /// 1 枚の Polygon として描ける。
  MapLibreFeature _buildFeature(CircleState state) => mapLibreFeature(
    'circle-${state.id}',
    'Polygon',
    [
      _closedRing(
        circleToRing(
          center: state.center,
          radiusMeters: state.radiusMeters,
          geodesic: state.geodesic,
        ),
      ),
    ],
    {
      MapLibreCircleLayerProp.FILL_COLOR: state.fillColor
          .toMapLibreColorString(),
      MapLibreCircleLayerProp.STROKE_COLOR: state.strokeColor
          .toMapLibreColorString(),
      MapLibreCircleLayerProp.STROKE_WIDTH: state.strokeWidth,
      MapLibreCircleLayerProp.Z_INDEX: effectiveZIndex(state),
    },
  );
}
