enum MapCapability {
  Marker('marker'),
  Polyline('polyline'),
  Polygon('polygon'),
  Circle('circle'),
  GroundImage('groundImage'),
  RasterLayer('rasterLayer'),
  PolygonHoles('polygonHoles'),
  ClickPassthrough('clickPassthrough'),
  MarkerDrag('markerDrag'),
  CameraTilt('cameraTilt'),
  CameraRotate('cameraRotate'),
  CameraRestriction('cameraRestriction'),
  ScreenProjectionSync('screenProjectionSync'),
  GestureScroll('gestureScroll'),
  GestureZoom('gestureZoom'),
  GestureRotate('gestureRotate'),
  GestureTilt('gestureTilt');

  const MapCapability(this.id);
  final String id;

  static final _byId = {
    for (final capability in values) capability.id: capability
  };
  static MapCapability? fromId(String id) => _byId[id];
}

sealed class MapCapabilityStatus {
  const MapCapabilityStatus(this.reason);

  static const Supported = _Supported();
  static const Unknown = _Unknown();
  const factory MapCapabilityStatus.Degraded(String reason) = Degraded;
  const factory MapCapabilityStatus.Approximated(String reason) = Approximated;
  const factory MapCapabilityStatus.Unsupported(String reason) = Unsupported;

  final String? reason;
  bool get isFullySupported => this is _Supported;
  bool get isUsable =>
      this is _Supported || this is Degraded || this is Approximated;
  bool get isKnownUnsupported => this is Unsupported;

  @override
  bool operator ==(Object other) =>
      other is MapCapabilityStatus &&
      other.runtimeType == runtimeType &&
      other.reason == reason;
  @override
  int get hashCode => Object.hash(runtimeType, reason);
}

final class _Supported extends MapCapabilityStatus {
  const _Supported() : super(null);
}

final class _Unknown extends MapCapabilityStatus {
  const _Unknown() : super(null);
}

final class Degraded extends MapCapabilityStatus {
  const Degraded(String super.reason);
}

final class Approximated extends MapCapabilityStatus {
  const Approximated(String super.reason);
}

final class Unsupported extends MapCapabilityStatus {
  const Unsupported(String super.reason);
}
