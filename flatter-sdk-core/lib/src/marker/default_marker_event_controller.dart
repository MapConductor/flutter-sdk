import '../features/geo_point.dart';
import 'marker.dart';
import 'marker_entity.dart';
import 'marker_event_controller_interface.dart';
import 'marker_manager.dart';
import 'marker_overlay_renderer_interface.dart';

class DefaultMarkerEventController<ActualMarker>
    implements
        MarkerEventControllerInterface<ActualMarker>,
        GeoMarkerClickTargetInterface<ActualMarker>,
        NativeMarkerClickTargetInterface<ActualMarker> {
  DefaultMarkerEventController(this._host);

  final MarkerEventHostInterface<ActualMarker> _host;
  MarkerEntityInterface<ActualMarker>? _selected;

  MarkerOverlayRendererInterface<ActualMarker> get renderer => _host.renderer;

  @override
  MarkerEntityInterface<ActualMarker>? find(GeoPointInterface position) =>
      _host.find(position);

  @override
  MarkerEntityInterface<ActualMarker>? getEntity(String id) =>
      _host.getEntity(id);

  @override
  void dispatchClick(MarkerState state) => _host.dispatchClick(state);

  void dispatchDragStart(MarkerState state) => _host.dispatchDragStart(state);
  void dispatchDrag(MarkerState state) => _host.dispatchDrag(state);
  void dispatchDragEnd(MarkerState state) => _host.dispatchDragEnd(state);

  MarkerEntityInterface<ActualMarker>? getSelectedMarker() => _selected;

  void setSelectedMarker(MarkerEntityInterface<ActualMarker>? entity) {
    final previous = _selected;
    _selected = entity;
    renderer.onDragSelectionChanged(previous, entity);
  }

  void updateDragPosition(GeoPointInterface position) =>
      renderer.onDragPositionChanged(position);

  void setClickListener(OnMarkerEventHandler? listener) =>
      _host.clickListener = listener;
  void setDragStartListener(OnMarkerEventHandler? listener) =>
      _host.dragStartListener = listener;
  void setDragListener(OnMarkerEventHandler? listener) =>
      _host.dragListener = listener;
  void setDragEndListener(OnMarkerEventHandler? listener) =>
      _host.dragEndListener = listener;
  void setAnimateStartListener(OnMarkerEventHandler? listener) =>
      _host.animateStartListener = listener;
  void setAnimateEndListener(OnMarkerEventHandler? listener) =>
      _host.animateEndListener = listener;
}

mixin MarkerEventHostInterface<ActualMarker> {
  MarkerManager<ActualMarker> get markerManager;
  MarkerOverlayRendererInterface<ActualMarker> get renderer;
  MarkerEntityInterface<ActualMarker>? getEntity(String id);
  MarkerEntityInterface<ActualMarker>? find(GeoPointInterface position);
  MarkerEntityInterface<ActualMarker>? findClickable(
      GeoPointInterface position);

  OnMarkerEventHandler? clickListener;
  OnMarkerEventHandler? dragStartListener;
  OnMarkerEventHandler? dragListener;
  OnMarkerEventHandler? dragEndListener;
  OnMarkerEventHandler? animateStartListener;
  OnMarkerEventHandler? animateEndListener;

  void dispatchClick(MarkerState state) {
    if (!state.clickable) return;
    state.onClick?.call(state);
    clickListener?.call(state);
  }

  void dispatchDragStart(MarkerState state) {
    state.onDragStart?.call(state);
    dragStartListener?.call(state);
  }

  void dispatchDrag(MarkerState state) {
    state.onDrag?.call(state);
    dragListener?.call(state);
  }

  void dispatchDragEnd(MarkerState state) {
    state.onDragEnd?.call(state);
    dragEndListener?.call(state);
  }

  void dispatchAnimateStart(MarkerState state) {
    state.onAnimateStart?.call(state);
    animateStartListener?.call(state);
  }

  void dispatchAnimateEnd(MarkerState state) {
    state.onAnimateEnd?.call(state);
    animateEndListener?.call(state);
  }
}
