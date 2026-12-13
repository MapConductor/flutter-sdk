import 'dart:async';

import '../features/geo_point.dart';
import '../map/map_view_holder_interface.dart';
import 'marker.dart';
import 'marker_draw_order.dart';
import 'marker_entity.dart';

class MarkerOverlayRendererInterfaceAddParamsInterface {
  const MarkerOverlayRendererInterfaceAddParamsInterface({required this.state, required this.bitmapIcon});
  final MarkerState state;
  final BitmapIcon bitmapIcon;
}

class MarkerOverlayRendererInterfaceChangeParamsInterface<ActualMarker> {
  const MarkerOverlayRendererInterfaceChangeParamsInterface({
    required this.current,
    required this.prev,
    required this.bitmapIcon,
  });
  final MarkerEntityInterface<ActualMarker> current;
  final MarkerEntityInterface<ActualMarker> prev;
  final BitmapIcon bitmapIcon;
}

abstract class MarkerOverlayRendererInterface<ActualMarker> {
  OnMarkerEventHandler? animateStartListener;
  OnMarkerEventHandler? animateEndListener;

  MapViewHolderInterface<Object?, Object?> get holder;

  FutureOr<List<ActualMarker?>> onAdd(List<MarkerOverlayRendererInterfaceAddParamsInterface> data);
  FutureOr<List<ActualMarker?>> onChange(
      List<MarkerOverlayRendererInterfaceChangeParamsInterface<ActualMarker>> data);
  FutureOr<void> onRemove(List<MarkerEntityInterface<ActualMarker>> data);
  FutureOr<void> onAnimate(MarkerEntityInterface<ActualMarker> entity);
  FutureOr<void> onPostProcess();

  FutureOr<void> onDrawOrderFrameChanged(MarkerDrawOrderFrame frame,
      List<MarkerEntityInterface<ActualMarker>> entities) {}

  void onDragSelectionChanged(MarkerEntityInterface<ActualMarker>? previous,
      MarkerEntityInterface<ActualMarker>? current) {}
  void onDragPositionChanged(GeoPointInterface position) {}
}
