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
    await notifyCameraPositionChanged(current);
    if (_disposed || ticket != _cameraRevision) return null;
    if (idle) notifyCameraMoveEnd(current);
    return current;
  }

  Future<void> cameraMove(
    MapCameraPosition position, {
    Duration? duration,
  }) async {
    final current = map.cameraPosition;
    final resolved = current == null
        ? position
        : position.resolvedOnto(cameraFromNative(current));
    final paddings = resolved.paddings;
    if (paddings != null)
      _padding = MapPaddings.from(paddings).resolvedOnto(_padding);
    _logicalTilt = resolved.tilt;
    final padded = CameraPaddingEmulation.toNativeCamera(
      resolved.copy(paddings: _padding),
      fov: _mapLibreFov,
      viewportHeight: holder.size?.height ?? 0,
    );
    final update = ml.CameraUpdate.newCameraPosition(
      mapLibreCameraPosition(padded),
    );
    if (duration == null || duration == Duration.zero) {
      await map.moveCamera(update);
    } else {
      await map.animateCamera(update, duration: duration);
    }
  }

  @override
  void moveCamera(MapCameraPosition position) =>
      unawaited(cameraMove(position));
  @override
  void animateCamera(MapCameraPosition position, int duration) => unawaited(
    cameraMove(position, duration: Duration(milliseconds: duration)),
  );
  @override
  void applyUISettings(MapUISettings settings) {
    onUISettings?.call(settings);
    final camera = map.cameraPosition;
    if (camera != null) {
      unawaited(
        cameraMove(cameraFromNative(camera).copy(paddings: settings.paddings)),
      );
    } else {
      _padding = settings.paddings.resolvedOnto(_padding);
    }
  }

  @override
  void setCameraRestriction(CameraRestriction? restriction) =>
      onCameraRestriction?.call(restriction);

  @override
  void fitBounds(GeoRectBounds bounds, int padding) {
    final native = bounds.toLatLngBounds();
    if (native == null) return;
    final p = padding.toDouble();
    unawaited(
      map
          .moveCamera(
            ml.CameraUpdate.newLatLngBounds(
              native,
              left: p,
              top: p,
              right: p,
              bottom: p,
            ),
          )
          .then<void>((_) {}),
    );
  }
}
