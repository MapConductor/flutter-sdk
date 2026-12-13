part of 'maplibre_view_controller.dart';

mixin _MapLibreViewControllerGestures on _MapLibreControllerBase {
  @override
  bool dispatchMarkerTap(GeoPointInterface position) =>
      dispatchGeoMarkerClick(position);

  Future<void> tap(math.Point<double> pixel, ml.LatLng position) async {
    final point = mapConductorPoint(position);
    final all = markers.allEntities().toList();
    final candidates = all.length <= 256
        ? all
        : markers.markerManager.findMarkersInBounds(
            await holder.boundsOfScreenRect(
              pixel.x - 256,
              pixel.y - 256,
              pixel.x + 256,
              pixel.y + 256,
            ),
          );
    final entities = candidates.where(
      (entity) => entity.visible && entity.isRendered,
    );
    await holder.withTapProjection(
      point,
      pixel,
      entities.map((entity) => entity.state.position),
      () {
        if (!_disposed) dispatchTap(point);
      },
    );
  }

  MarkerEntityInterface<MapLibreActualMarker>? _dragging;

  /// maplibre_gl reports drags of features with `draggable: true`. The
  /// dragged marker moves to the renderer's drag layer for the gesture, as
  /// android-sdk's drag selection does.
  void _onFeatureDrag(
    math.Point<double> pixel,
    ml.LatLng origin,
    ml.LatLng current,
    ml.LatLng delta,
    String id,
    ml.Annotation? annotation,
    ml.DragEventType event,
  ) {
    if (_disposed) return;
    const prefix = 'marker-';
    final stateId = id.startsWith(prefix) ? id.substring(prefix.length) : id;
    switch (event) {
      case ml.DragEventType.start:
        final entity = markers.getEntity(stateId);
        if (entity == null || !entity.state.draggable) return;
        _dragging = entity;
        _markerRenderer.onDragSelectionChanged(null, entity);
        markers.dispatchDragStart(entity.state);
      case ml.DragEventType.drag:
        final entity = _dragging;
        if (entity == null || entity.state.id != stateId) return;
        final position = mapConductorPoint(current);
        _markerRenderer.onDragPositionChanged(position);
        markers.dispatchDrag(entity.state);
      case ml.DragEventType.end:
        final entity = _dragging;
        if (entity == null || entity.state.id != stateId) return;
        _dragging = null;
        entity.state.position = mapConductorPoint(current);
        _markerRenderer.onDragSelectionChanged(entity, null);
        markers.dispatchDragEnd(entity.state);
        unawaited(markers.commitDrag(entity.state));
    }
  }
}
