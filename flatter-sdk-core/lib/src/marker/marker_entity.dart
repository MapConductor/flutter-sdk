import 'marker_icon_revision.dart';
import 'marker.dart';

abstract interface class MarkerEntityInterface<ActualMarker> {
  ActualMarker? get marker;
  set marker(ActualMarker? value);
  MarkerState get state;
  MarkerFingerPrint get fingerPrint;
  bool get visible;
  set visible(bool value);
  bool get isRendered;
  set isRendered(bool value);
  bool get tiling;
  set tiling(bool value);
}

class MarkerEntity<ActualMarker>
    implements MarkerEntityInterface<ActualMarker> {
  MarkerEntity({
    required this.marker,
    required this.state,
    this.visible = true,
    this.isRendered = false,
    this.tiling = false,
  })  : fingerPrint = state.fingerPrint(),
        iconRevision = state.iconRevision;

  @override
  ActualMarker? marker;
  @override
  final MarkerState state;
  @override
  final MarkerFingerPrint fingerPrint;
  @override
  bool visible;
  @override
  bool isRendered;
  final int iconRevision;
  @override
  bool tiling;
}
