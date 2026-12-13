import 'marker_animation_overlay.dart';
import 'marker.dart';

abstract interface class MarkerCapableInterface {
  void setMarkerAnimationOverlayHost(MarkerAnimationOverlayHost? host);
  Future<void> compositionMarkers(List<MarkerState> data);
  Future<void> updateMarker(MarkerState state);
  bool hasMarker(MarkerState state);
  void setOnMarkerDragStart(OnMarkerEventHandler? listener);
  void setOnMarkerDrag(OnMarkerEventHandler? listener);
  void setOnMarkerDragEnd(OnMarkerEventHandler? listener);
  void setOnMarkerAnimateStart(OnMarkerEventHandler? listener);
  void setOnMarkerAnimateEnd(OnMarkerEventHandler? listener);
  void setOnMarkerClickListener(OnMarkerEventHandler? listener);
}
