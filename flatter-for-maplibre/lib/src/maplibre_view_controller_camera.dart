part of 'maplibre_view_controller.dart';

mixin _MapLibreViewControllerCamera on _MapLibreControllerBase {
  MapCameraPosition cameraFromNative(
    ml.CameraPosition position, {
    VisibleRegion? region,
  }) {
    return MapLibreCameraStateSnapshot(
      cameraPosition: position,
      logicalTiltHint: _logicalTilt,
      paddings: _padding,
      viewportHeight: holder.size?.height ?? 0,
    ).toMapCameraPosition().copy(visibleRegion: region);
  }

  Future<MapCameraPosition?> syncCamera({bool idle = false}) async {
    final position = map.cameraPosition;
    if (position == null || _disposed) return null;
    final snapshot = MapLibreCameraStateSnapshot(
      cameraPosition: position,
      logicalTiltHint: _logicalTilt,
      paddings: _padding,
      viewportHeight: holder.size?.height ?? 0,
    );
    final ticket = ++_cameraRevision;
    final region = await holder.visibleRegion();
    if (_disposed || ticket != _cameraRevision) return null;
    final current = snapshot.toMapCameraPosition().copy(visibleRegion: region);
    await notifyMapCameraPosition(current);
    if (_disposed || ticket != _cameraRevision) return null;
    if (idle) notifyCameraMoveEnd(current);
    return current;
  }

  /// The logical camera the map shows now, or null before it has one.
  MapCameraPosition? readLogicalCameraPosition() {
    final position = map.cameraPosition;
    return position == null ? null : cameraFromNative(position);
  }

  /// The map's height in logical pixels (dp), for the padding emulation.
  double viewportHeightDp() => holder.size?.height ?? 0;

  /// The camera with paddings replaced by a shifted centre. MapLibre's own
  /// padding stays zero. Null paddings keep the current ones.
  MapCameraPosition toNativeCamera(MapCameraPosition position) {
    final paddings = position.paddings;
    if (paddings != null) {
      _padding = MapPaddings.from(paddings).resolvedOnto(_padding);
    }
    return CameraPaddingEmulation.toNativeCamera(
      position.copy(paddings: _padding),
      fov: _mapLibreFov,
      viewportHeight: viewportHeightDp(),
    );
  }

  /// [camera] with the visible region of the map now.
  Future<MapCameraPosition?> getMapCameraPosition(
    MapCameraPositionInterface camera,
  ) async {
    final visibleRegion = await holder.visibleRegion();
    return MapCameraPosition.from(camera).copy(visibleRegion: visibleRegion);
  }

  Future<void> handleMoveCamera(MapCameraPosition position) =>
      _cameraUpdate(position, null);

  Future<void> handleAnimateCamera(MapCameraPosition position, int duration) =>
      _cameraUpdate(position, Duration(milliseconds: duration));

  Future<void> _cameraUpdate(
    MapCameraPosition position,
    Duration? duration,
  ) async {
    final current = readLogicalCameraPosition();
    final resolved = current == null
        ? position
        : position.resolvedOnto(current);
    _logicalTilt = resolved.tilt;
    final update = ml.CameraUpdate.newCameraPosition(
      mapLibreCameraPosition(toNativeCamera(resolved)),
    );
    if (duration == null || duration == Duration.zero) {
      await map.moveCamera(update);
    } else {
      await map.animateCamera(update, duration: duration);
    }
  }

  Future<void> handleFitBounds(GeoRectBounds bounds, int padding) async {
    final native = bounds.toLatLngBounds();
    if (native == null) return;
    final p = padding.toDouble();
    await map.moveCamera(
      ml.CameraUpdate.newLatLngBounds(
        native,
        left: p,
        top: p,
        right: p,
        bottom: p,
      ),
    );
  }

  /// maplibre_gl takes the camera bounds as a widget parameter, so the
  /// restriction goes to the widget.
  void handleCameraRestriction(CameraRestriction? restriction) =>
      onCameraRestriction?.call(restriction);

  @override
  void applyUISettings(MapUISettings settings) {
    onUISettings?.call(settings);
    final camera = readLogicalCameraPosition();
    if (camera != null) {
      unawaited(handleMoveCamera(camera.copy(paddings: settings.paddings)));
    } else {
      _padding = settings.paddings.resolvedOnto(_padding);
    }
  }
}
