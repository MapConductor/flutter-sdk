part of 'google_map_view_controller.dart';

// カメラの適用と、Google Maps からのカメライベントの受け口。
// Google Maps だけは範囲制限もズーム制限もネイティブ API があるので、
// 他プロバイダのような停止時クランプは要らない。
mixin _GoogleMapViewControllerCamera on _GoogleMapViewControllerBase {
  /// 地図の高さ（dp）。パディングのエミュレーションで遠近を解くのに使う。
  /// Flutter's layout size is logical already (android-sdk divides the view
  /// height by the density).
  double viewportHeightDp() => holder.size?.height ?? 0;

  /// パディングを中心のずらしに置き換えたカメラ。paddings が null なら今のパディングを使い続ける。
  MapCameraPosition toNativeCamera(MapCameraPosition position) {
    final paddings = position.paddings;
    if (paddings != null) cameraPaddings = paddings;
    return CameraPaddingEmulation.toNativeCamera(
      position.copy(paddings: cameraPaddings),
      fov: GOOGLE_VERTICAL_FOV,
      viewportHeight: viewportHeightDp(),
    );
  }

  /// The logical camera the map shows now (no visible region). Android's
  /// `getMapCameraPosition` reads it synchronously; the visible region needs
  /// the projection, which [getMapCameraPosition] adds.
  MapCameraPosition readLogicalCameraPosition() =>
      CameraPaddingEmulation.fromNativeCamera(
        holder.map.cameraPosition.toMapCameraPosition(),
        paddings: cameraPaddings,
        fov: GOOGLE_VERTICAL_FOV,
        viewportHeight: viewportHeightDp(),
      );

  /// android-sdk の `getMapCameraPosition`: the camera with the visible
  /// region of the map now.
  Future<MapCameraPosition> getMapCameraPosition() async {
    final camera = readLogicalCameraPosition();
    final visibleRegion = await holder.visibleRegion();
    return camera.copy(visibleRegion: visibleRegion);
  }

  Future<void> handleMoveCamera(MapCameraPosition position) async {
    if (_disposed) return;
    final dstCameraPosition = toNativeCamera(position).toCameraPosition();
    await holder.map.moveCamera(
      gm.CameraUpdate.newCameraPosition(dstCameraPosition),
    );
  }

  Future<void> handleAnimateCamera(
    MapCameraPosition position,
    int duration,
  ) async {
    if (_disposed) return;
    final dstCameraPosition = toNativeCamera(position).toCameraPosition();
    // The plugin reports the end of the animation as a camera idle event,
    // which emits the camera move end (Android's CancelableCallback).
    await holder.map.animateCamera(
      gm.CameraUpdate.newCameraPosition(dstCameraPosition),
      duration: Duration(milliseconds: duration),
    );
  }

  Future<void> handleFitBounds(GeoRectBounds bounds, int padding) async {
    final latLngBounds = bounds.toLatLngBounds();
    if (latLngBounds == null || _disposed) return;
    // The plugin takes the padding in logical pixels.
    await holder.map.moveCamera(
      gm.CameraUpdate.newLatLngBounds(latLngBounds, padding.toDouble()),
    );
  }

  Future<void> handleCameraRestriction(CameraRestriction? restriction) async {
    if (_disposed) return;
    // Google Maps の統一ズームはネイティブズームそのものなので変換不要。
    await holder.map.setLatLngBoundsForCameraTarget(
      restriction?.bounds?.toLatLngBounds(),
    );
    await holder.map.setMinMaxZoomPreference(
      restriction?.minZoom,
      restriction?.maxZoom,
    );
  }

  /// Reads the camera and the visible region, and hands them to the
  /// overlays and listeners (android-sdk's `emitCameraPosition`).
  Future<MapCameraPosition?> syncCamera({bool idle = false}) async {
    if (_disposed) return null;
    final ticket = ++_cameraRevision;
    final size = holder.size;
    // At rest the camera is re-read from the map (no camera getter; see
    // GoogleMapPlatformMap.refreshCameraPosition).
    if (idle && size != null) await holder.map.refreshCameraPosition(size);
    final current = await getMapCameraPosition();
    // A newer read supersedes this one for the listeners; the caller still
    // gets the camera it asked for.
    if (_disposed) return null;
    if (ticket != _cameraRevision) return current;
    await notifyMapCameraPosition(current);
    if (!_disposed && idle && ticket == _cameraRevision) {
      notifyCameraMoveEnd(current);
    }
    return current;
  }

  Timer? _cameraTick;

  /// Camera moves arrive per frame; reading the visible region takes
  /// platform round trips, so moves are read at most every 80 ms.
  void handleCameraMove() {
    if (_disposed || _cameraTick != null) return;
    _cameraTick = Timer(const Duration(milliseconds: 80), () {
      _cameraTick = null;
      unawaited(syncCamera());
    });
  }

  Future<void> handleCameraIdle() async {
    _cameraTick?.cancel();
    _cameraTick = null;
    rasterLayerController.onCameraIdle();
    await syncCamera(idle: true);
  }

  void handleCameraMoveStarted() {
    if (_disposed) return;
    notifyCameraMoveStart(readLogicalCameraPosition());
  }
}
