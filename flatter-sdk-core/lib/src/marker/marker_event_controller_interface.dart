import 'clickable_marker.dart';
import '../features/geo_point.dart';
import 'marker.dart';
import 'marker_entity.dart';

abstract interface class MarkerEventControllerInterface<ActualMarker> {}

abstract interface class GeoMarkerClickTargetInterface<ActualMarker> {
  MarkerEntityInterface<ActualMarker>? find(GeoPointInterface position);
  void dispatchClick(MarkerState state);
}

abstract interface class NativeMarkerClickTargetInterface<ActualMarker> {
  MarkerEntityInterface<ActualMarker>? getEntity(String id);
  void dispatchClick(MarkerState state);
}

extension NativeMarkerClickTargets<ActualMarker>
    on Iterable<NativeMarkerClickTargetInterface<ActualMarker>> {
  bool dispatchNativeMarkerClick(Object? tag) {
    if (tag is! String) return false;
    for (final target in this) {
      final entity = target.getEntity(tag);
      if (entity == null) continue;
      if (entity.state.clickable) target.dispatchClick(entity.state);
      return true;
    }
    return false;
  }
}

extension GeoMarkerClickTargets<ActualMarker>
    on Iterable<GeoMarkerClickTargetInterface<ActualMarker>> {
  bool dispatchGeoMarkerClick(GeoPointInterface position) {
    for (final target in this) {
      final entity = target.find(position).clickableOnly();
      if (entity == null) continue;
      target.dispatchClick(entity.state);
      return true;
    }
    return false;
  }
}
