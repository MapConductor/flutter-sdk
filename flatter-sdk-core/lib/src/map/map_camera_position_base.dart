import '../overlay_value_hash.dart';
import '../features/geo_point.dart';
import '../features/geo_rect_bounds.dart';
import 'map_paddings_impl.dart';

class VisibleRegion {
  const VisibleRegion({
    required this.bounds,
    this.nearLeft,
    this.nearRight,
    this.farLeft,
    this.farRight,
  });

  final GeoRectBounds bounds;
  final GeoPointInterface? nearLeft;
  final GeoPointInterface? nearRight;
  final GeoPointInterface? farLeft;
  final GeoPointInterface? farRight;
}

abstract interface class MapCameraPositionInterface {
  GeoPointInterface get position;
  double get zoom;
  double get bearing;
  double get tilt;
  MapPaddingsInterface? get paddings;
  VisibleRegion? get visibleRegion;
  double? get fov;
}

class MapCameraPosition implements MapCameraPositionInterface, CameraTarget {
  MapCameraPosition({
    required GeoPointInterface position,
    double? zoom,
    double? bearing,
    double? tilt,
    this.paddings = MapPaddings.Zeros,
    this.visibleRegion,
    this.fov,
  })  : position = GeoPoint.from(position),
        _zoom = zoom,
        _bearing = bearing,
        _tilt = tilt;

  /// [cameraPosition] itself when it is a [MapCameraPosition], otherwise a
  /// copy of its values. android-sdk declares this per provider as
  /// `MapCameraPosition.Companion.from`; Dart has no static extensions.
  factory MapCameraPosition.from(MapCameraPositionInterface cameraPosition) =>
      cameraPosition is MapCameraPosition
          ? cameraPosition
          : MapCameraPosition(
              position: cameraPosition.position,
              zoom: cameraPosition.zoom,
              bearing: cameraPosition.bearing,
              tilt: cameraPosition.tilt,
              paddings: cameraPosition.paddings,
              visibleRegion: cameraPosition.visibleRegion,
              fov: cameraPosition.fov,
            );

  static final Default = MapCameraPosition(
    position: GeoPoint.fromLatLong(0, 0),
    zoom: 0,
    bearing: 0,
    tilt: 0,
  );

  final GeoPoint position;
  final MapPaddingsInterface? paddings;
  final VisibleRegion? visibleRegion;
  final double? fov;
  final double? _zoom;
  final double? _bearing;
  final double? _tilt;

  double get zoom => _zoom ?? 0;
  double get bearing => _bearing ?? 0;
  double get tilt => _tilt ?? 0;
  bool get isZoomSpecified => _zoom != null;
  bool get isBearingSpecified => _bearing != null;
  bool get isTiltSpecified => _tilt != null;

  bool equals(MapCameraPositionInterface other) =>
      position == other.position &&
      (zoom - other.zoom).abs() < 1e-2 &&
      (bearing - other.bearing).abs() < 1e-2 &&
      (tilt - other.tilt).abs() < 1e-2;

  @override
  int get hashCode => combineOverlayHashes([
        position.hashCode,
        overlayDoubleHash(zoom),
        overlayDoubleHash(bearing),
        overlayDoubleHash(tilt),
        overlayValueHash(paddings),
        overlayValueHash(visibleRegion)
      ]);
  MapCameraPosition copy({
    GeoPointInterface? position,
    double? zoom,
    double? bearing,
    double? tilt,
    MapPaddingsInterface? paddings,
    VisibleRegion? visibleRegion,
    double? fov,
  }) =>
      MapCameraPosition(
        position: position == null ? this.position : GeoPoint.from(position),
        zoom: zoom ?? _zoom,
        bearing: bearing ?? _bearing,
        tilt: tilt ?? _tilt,
        paddings: paddings ?? this.paddings,
        visibleRegion: visibleRegion ?? this.visibleRegion,
        fov: fov ?? this.fov,
      );

  MapCameraPosition resolvedOnto(MapCameraPositionInterface current) {
    final padding = paddings;
    final partial =
        padding is MapPaddings && !padding.isFullySpecified ? padding : null;
    if (isZoomSpecified &&
        isBearingSpecified &&
        isTiltSpecified &&
        partial == null) return this;
    return MapCameraPosition(
      position: position,
      zoom: _zoom ?? current.zoom,
      bearing: _bearing ?? current.bearing,
      tilt: _tilt ?? current.tilt,
      paddings: partial?.resolvedOnto(current.paddings) ?? paddings,
      visibleRegion: visibleRegion,
      fov: fov,
    );
  }
}
