part of 'google_map_view_controller.dart';

/// 地図のタップ処理。
///
/// カスケード（marker → circle → groundImage → polyline → polygon → map）は
/// コアの [BaseMapViewController.dispatchTap] が回す。
///
/// マーカーのヒットテストはアイコン矩形で判定するため座標を画面へ投影する。
/// android-sdk は `Projection` を同期で使う。プラグインの投影は非同期なので、
/// 候補のマーカーを先に投影してからカスケードを同期で回す
/// （[GoogleMapViewHolder.withTapProjection]）。
///
/// ネイティブの `Marker` として描かれたマーカーは `onMarkerTap` が先に拾うので、
/// ここへは来ない。ここで拾うのは**タイル描画されたマーカー**で、それは
/// [GoogleMapViewController.dispatchMarkerTap] が担う。
mixin _GoogleMapViewControllerGestures on _GoogleMapViewControllerBase {
  /// The markers of every event controller, for the tap's screen projection.
  Iterable<MarkerManager<GoogleMapActualMarker>> get _markerManagers =>
      markerEventControllers
          .map((controller) => controller.renderer)
          .whereType<GoogleMapMarkerRenderer>()
          .map((renderer) => renderer.markerManager)
          .whereType<MarkerManager<GoogleMapActualMarker>>();

  Future<void> handleMapClick(gm.LatLng position) async {
    final touchPosition = position.toGeoPoint();
    final pixel = await holder.map.toScreenLocation(position);
    await tap(math.Point(pixel.dx, pixel.dy), touchPosition);
  }

  /// Runs the tap cascade for a tap at [pixel] (logical pixels) on
  /// [touchPosition].
  Future<void> tap(
    math.Point<double> pixel,
    GeoPointInterface touchPosition,
  ) async {
    if (_disposed) return;
    final managers = _markerManagers.toList();
    final count = managers.fold<int>(
      0,
      (sum, manager) => sum + manager.allEntities().length,
    );
    GeoRectBounds? bounds;
    if (count > 256) {
      bounds = await holder.boundsOfScreenRect(
        pixel.x - 256,
        pixel.y - 256,
        pixel.x + 256,
        pixel.y + 256,
      );
    }
    final candidates = [
      for (final manager in managers)
        ...(bounds == null
            ? manager.allEntities()
            : manager.findMarkersInBounds(bounds)),
    ];
    final entities = candidates.where(
      (entity) => entity.visible && entity.isRendered,
    );
    await holder.withTapProjection(
      touchPosition,
      pixel,
      entities.map((entity) => entity.state.position),
      () {
        if (!_disposed) dispatchTap(touchPosition);
      },
    );
  }
}
