part of 'maplibre_view_controller.dart';

mixin _MapLibreViewControllerGestures on _MapLibreControllerBase {
  /// マーカーのヒットテスト。クリックカスケードの先頭。
  ///
  /// android-sdk と同じく、登録済みのイベントコントローラ（本体のマーカーと
  /// クラスタリングなどのグループ）を登録順にコアの `dispatchGeoMarkerClick`
  /// へ委ねる（`clickable = false` の透過もそちら）。
  @override
  bool dispatchMarkerTap(GeoPointInterface position) =>
      markerEventControllers.dispatchGeoMarkerClick(position);

  /// The markers of every event controller, for the tap's screen projection.
  Iterable<MarkerManager<MapLibreActualMarker>> get _markerManagers =>
      markerEventControllers
          .map((controller) => controller.renderer)
          .whereType<MapLibreMarkerOverlayRenderer>()
          .map((renderer) => renderer.markerManager);

  Future<void> tap(math.Point<double> pixel, ml.LatLng position) async {
    final point = mapConductorPoint(position);
    final managers = _markerManagers.toList();
    final count = managers.fold<int>(
      0,
      (sum, manager) => sum + manager.allEntities().length,
    );
    GeoRectBounds? bounds;
    if (count > 256) {
      bounds = await holder.boundsOfScreenRect(
        pixel.x - 256,
        pixel.y - 256,
        pixel.x + 256,
        pixel.y + 256,
      );
    }
    final candidates = [
      for (final manager in managers)
        ...(bounds == null
            ? manager.allEntities()
            : manager.findMarkersInBounds(bounds)),
    ];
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
  DefaultMarkerEventController<MapLibreActualMarker>? _activeDragController;

  /// maplibre_gl reports drags of features with `draggable: true`. The
  /// dragged marker moves to its renderer's drag layer for the gesture, as
  /// android-sdk's drag selection does; the event controller that owns the
  /// feature (the main markers or a group) handles it.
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
        for (final controller in markerEventControllers) {
          final entity = controller.getEntity(stateId);
          if (entity == null) continue;
          if (!entity.state.draggable) return;
          _dragging = entity;
          _activeDragController = controller;
          controller.setSelectedMarker(entity);
          controller.dispatchDragStart(entity.state);
          return;
        }
      case ml.DragEventType.drag:
        final entity = _dragging;
        final controller = _activeDragController;
        if (entity == null ||
            controller == null ||
            entity.state.id != stateId) {
          return;
        }
        final position = mapConductorPoint(current);
        controller.updateDragPosition(position);
        controller.dispatchDrag(entity.state);
      case ml.DragEventType.end:
        final entity = _dragging;
        final controller = _activeDragController;
        if (entity == null ||
            controller == null ||
            entity.state.id != stateId) {
          return;
        }
        _dragging = null;
        _activeDragController = null;
        entity.state.position = mapConductorPoint(current);
        controller.setSelectedMarker(null);
        controller.dispatchDragEnd(entity.state);
        // A group's markers follow the state write through its collector.
        if (identical(controller.renderer, _markerRenderer)) {
          unawaited(markers.commitDrag(entity.state));
        }
    }
  }
}
