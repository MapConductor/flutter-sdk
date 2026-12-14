import 'dart:async';
import 'dart:math' as math;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

import 'geo_rect_bounds.dart';
import 'google_map_design.dart';
import 'google_map_type_alias.dart';
import 'google_map_view_controller_interface.dart';
import 'google_map_view_holder.dart';
import 'circle/google_map_circle_controller.dart';
import 'groundimage/google_map_ground_image_controller.dart';
import 'marker/google_map_marker_controller.dart';
import 'marker/google_map_marker_renderer.dart';
import 'polygon/google_map_polygon_controller.dart';
import 'polyline/google_map_polyline_controller.dart';
import 'raster/google_map_raster_layer_controller.dart';
import 'zoom/zoom_altitude_converter.dart';

export 'google_map_view_controller_interface.dart';
export 'marker/google_map_marker_controller.dart';

part 'map_camera_position.dart';
part 'google_map_view_controller_camera.dart';
part 'google_map_view_controller_gestures.dart';

abstract class _GoogleMapViewControllerBase extends BaseMapViewController
    implements GoogleMapViewControllerInterface {
  _GoogleMapViewControllerBase({
    required this.holder,
    required this.markerController,
    required this.polylineController,
    required this.polygonController,
    required this.groundImageController,
    required this.circleController,
    required this.rasterLayerController,
  });

  @override
  final GoogleMapViewHolder holder;
  final GoogleMapMarkerController markerController;
  final GoogleMapPolylineController polylineController;
  final GoogleMapPolygonController polygonController;
  final GoogleMapGroundImageController groundImageController;
  final GoogleMapCircleController circleController;
  final GoogleMapRasterLayerController rasterLayerController;

  /// The main marker controller's and every strategy group's (clustering)
  /// event controllers, in registration order: android-sdk's
  /// `markerEventControllers`.
  final markerEventControllers =
      <DefaultMarkerEventController<GoogleMapActualMarker>>[];

  /// 今カメラに付いているパディング（dp）。
  ///
  /// `GoogleMap.setPadding` は使わない。付けた瞬間に画面がずれてアニメーションの始まりが
  /// 跳ぶうえ、ロゴやコントロールまで動くため。代わりにカメラ中心をずらして再現し
  /// （[CameraPaddingEmulation]）、読むときに元へ戻すためにここで覚えておく。
  MapPaddingsInterface cameraPaddings = MapPaddings.Zeros;

  OnMarkerEventHandler? markerClickListener;
  OnMarkerEventHandler? markerDragStartListener;
  OnMarkerEventHandler? markerDragListener;
  OnMarkerEventHandler? markerDragEndListener;
  OnMarkerEventHandler? markerAnimateStartListener;
  OnMarkerEventHandler? markerAnimateEndListener;

  /// The [MarkerRenderingSupportKey] registration made by
  /// [createGoogleMapViewController]; disposed with the controller.
  MapServiceRegistration? markerRenderingRegistration;

  /// Reports the settings [applyUISettings] applied, so that the view keeps
  /// them on its state (Compose reads them from the state).
  void Function(MapUISettings)? onUISettings;

  final _subscriptions = <StreamSubscription<Object?>>[];
  bool _disposed = false;
  int _cameraRevision = 0;
}

class GoogleMapViewController extends _GoogleMapViewControllerBase
    with _GoogleMapViewControllerCamera, _GoogleMapViewControllerGestures {
  GoogleMapViewController({
    required super.holder,
    required super.markerController,
    required super.polylineController,
    required super.polygonController,
    required super.groundImageController,
    required super.circleController,
    required super.rasterLayerController,
  }) {
    setupListeners();
    registerOverlayController(markerController);
    registerOverlayController(polygonController);
    registerOverlayController(polylineController);
    registerOverlayController(circleController);
    registerOverlayController(groundImageController);
    registerOverlayController(rasterLayerController);
    registerMarkerEventController(
      DefaultMarkerEventController(markerController),
    );

    // Wire up the RasterLayer callback for marker tile rendering
    markerController.setRasterLayerCallback(
      MarkerTileRasterLayerCallback((state) async {
        if (_disposed) return;
        if (state != null) {
          await rasterLayerController.upsert(state);
        } else {
          // Remove all marker tile layers
          final markerTileLayers = rasterLayerController.rasterLayerManager
              .allEntities()
              .where((entity) => entity.state.id.startsWith('marker-tile'))
              .toList();
          for (final entity in markerTileLayers) {
            await rasterLayerController.removeById(entity.state.id);
          }
        }
      }),
    );
  }

  /// Many polygons, polylines and circles are drawn as raster tiles, shown
  /// through the same RasterLayer controller as the marker tiles (upsert /
  /// removeById, never the app's layers). The Dart tile server starts
  /// asynchronously, so the view hands it in once it runs.
  void setTileServer(
    LocalTileServer server, {
    CircleTilingOptions circleTiling = CircleTilingOptions.Default,
    PolygonTilingOptions polygonTiling = PolygonTilingOptions.Default,
    PolylineTilingOptions polylineTiling = PolylineTilingOptions.Default,
  }) {
    polygonController.tiler =
        PolygonTiler(server: server, options: polygonTiling)
          ..onTemplate = (template, tileSize) =>
              _upsertTiles(POLYGON_TILE_LAYER_ID, template, tileSize);
    polylineController.tiler =
        PolylineTiler(server: server, options: polylineTiling)
          ..onTemplate = (template, tileSize) =>
              _upsertTiles(POLYLINE_TILE_LAYER_ID, template, tileSize);
    circleController.tiler = CircleTiler(server: server, options: circleTiling)
      ..onTemplate = (template, tileSize) =>
          _upsertTiles(CIRCLE_TILE_LAYER_ID, template, tileSize);
  }

  Future<void> _upsertTiles(String id, String? template, int tileSize) async {
    if (_disposed) return;
    if (template != null) {
      await rasterLayerController.upsert(
        RasterLayerState(
          id: id,
          source: RasterLayerSource.UrlTemplate(
            template: template,
            tileSize: tileSize,
          ),
        ),
      );
    } else {
      await rasterLayerController.removeById(id);
    }
  }

  @override
  void moveCamera(MapCameraPosition position) =>
      unawaited(handleMoveCamera(position));

  @override
  void animateCamera(MapCameraPosition position, int duration) =>
      unawaited(handleAnimateCamera(position, duration));

  @override
  void fitBounds(GeoRectBounds bounds, int padding) =>
      unawaited(handleFitBounds(bounds, padding));

  @override
  void setCameraRestriction(CameraRestriction? restriction) {
    super.setCameraRestriction(restriction);
    unawaited(handleCameraRestriction(restriction));
  }

  void onCameraMove() => handleCameraMove();

  Future<void> onCameraIdle() => handleCameraIdle();

  void onCameraMoveStarted() => handleCameraMoveStarted();

  Future<void> onMapClick(gm.LatLng position) => handleMapClick(position);

  /// タイル描画されたマーカーのヒットテスト。
  ///
  /// ネイティブの `Marker` として描かれたものは `onMarkerTap` が先に消費するので
  /// ここへは来ない（[NativeMarkerClickTargets.dispatchNativeMarkerClick]）。
  @override
  bool dispatchMarkerTap(GeoPointInterface position) =>
      markerEventControllers.dispatchGeoMarkerClick(position);

  void setupListeners() {
    final map = holder.map;
    _subscriptions.addAll([
      map.onCameraMoveStarted.listen((_) => onCameraMoveStarted()),
      map.onCameraMove.listen((_) => onCameraMove()),
      map.onCameraIdle.listen((_) => unawaited(onCameraIdle())),
      map.onTap.listen((event) => unawaited(onMapClick(event.position))),
      map.onLongPress.listen(
        (event) => emitMapLongClick(event.position.toGeoPoint()),
      ),
      map.onMarkerTap.listen((event) => onMarkerClick(event.value)),
      map.onMarkerDragStart.listen(
        (event) => onMarkerDragStart(event.value, event.position),
      ),
      map.onMarkerDrag.listen(
        (event) => onMarkerDrag(event.value, event.position),
      ),
      map.onMarkerDragEnd.listen(
        (event) => onMarkerDragEnd(event.value, event.position),
      ),
    ]);
  }

  @override
  void applyUISettings(MapUISettings settings) {
    onUISettings?.call(settings);
    unawaited(
      holder.map.setGestures(
        scroll: settings.scrollGesture,
        zoom: settings.zoomGesture,
        rotate: settings.rotateGesture,
        tilt: settings.tiltGesture,
      ),
    );
    // The paddings of the settings move the camera centre, as a camera's
    // paddings do (see [cameraPaddings]).
    final camera = readLogicalCameraPosition();
    if (!_paddingsEqual(settings.paddings, cameraPaddings)) {
      unawaited(handleMoveCamera(camera.copy(paddings: settings.paddings)));
    }
  }

  static bool _paddingsEqual(MapPaddingsInterface a, MapPaddingsInterface b) =>
      a.left == b.left &&
      a.top == b.top &&
      a.right == b.right &&
      a.bottom == b.bottom;

  @override
  Future<void> clearOverlays() async {
    await markerController.clear();
    await groundImageController.clear();
    await polylineController.clear();
    await polygonController.clear();
    await circleController.clear();
    await rasterLayerController.clear();
    // 拡張モジュール（クラスタリングなど）が登録した Strategy のマーカーも消す。
    await clearStrategyMarkerControllers();
  }

  @override
  void setMarkerAnimationOverlayHost(MarkerAnimationOverlayHost? host) {
    (markerController.renderer as GoogleMapMarkerRenderer)
            .animationOverlayHost =
        host;
  }

  @override
  void setOnCircleClickListener(OnCircleEventHandler? listener) {
    circleController.clickListener = listener;
  }

  @override
  void setOnMarkerDragStart(OnMarkerEventHandler? listener) {
    markerDragStartListener = listener;
    for (final controller in markerEventControllers) {
      controller.setDragStartListener(listener);
    }
  }

  @override
  void setOnMarkerDrag(OnMarkerEventHandler? listener) {
    markerDragListener = listener;
    for (final controller in markerEventControllers) {
      controller.setDragListener(listener);
    }
  }

  @override
  void setOnMarkerDragEnd(OnMarkerEventHandler? listener) {
    markerDragEndListener = listener;
    for (final controller in markerEventControllers) {
      controller.setDragEndListener(listener);
    }
  }

  @override
  void setOnMarkerAnimateStart(OnMarkerEventHandler? listener) {
    markerAnimateStartListener = listener;
    for (final controller in markerEventControllers) {
      controller.setAnimateStartListener(listener);
    }
  }

  @override
  void setOnMarkerAnimateEnd(OnMarkerEventHandler? listener) {
    markerAnimateEndListener = listener;
    for (final controller in markerEventControllers) {
      controller.setAnimateEndListener(listener);
    }
  }

  @override
  void setOnMarkerClickListener(OnMarkerEventHandler? listener) {
    markerClickListener = listener;
    for (final controller in markerEventControllers) {
      controller.setClickListener(listener);
    }
  }

  @override
  bool hasPolyline(PolylineState state) =>
      polylineController.polylineManager.hasEntity(state.id);

  @override
  bool hasGroundImage(GroundImageState state) =>
      groundImageController.groundImageManager.hasEntity(state.id);

  @override
  void setOnGroundImageClickListener(OnGroundImageEventHandler? listener) {
    groundImageController.clickListener = listener;
  }

  @override
  void setOnPolylineClickListener(OnPolylineEventHandler? listener) {
    polylineController.clickListener = listener;
  }

  @override
  void setOnPolygonClickListener(OnPolygonEventHandler? listener) {
    polygonController.clickListener = listener;
  }

  GoogleMapDesignType _mapDesignType = GoogleMapDesign.None;
  GoogleMapDesignTypeChangeHandler? _mapDesignTypeChangeListener;

  @override
  void setMapDesignType(GoogleMapDesignType value) {
    if (!_disposed) unawaited(holder.map.setMapType(googleMapType(value)));
    _mapDesignType = value;
    _mapDesignTypeChangeListener?.call(value);
  }

  @override
  void setMapDesignTypeChangeListener(
    GoogleMapDesignTypeChangeHandler listener,
  ) {
    _mapDesignTypeChangeListener = listener;
    listener(_mapDesignType);
  }

  /// android-sdk の `onMapLoaded`（`GoogleMap.OnMapLoadedCallback`）。The
  /// plugin has no map-loaded event; the view calls this once the map has
  /// its first camera.
  void onMapLoaded() {
    notifyMapInitialized();
    _mapDesignTypeChangeListener?.call(
      GoogleMapDesign.toMapDesignType(holder.map.mapType.index),
    );
  }

  /// Trigger an initial camera update after the view and map are ready.
  Future<MapCameraPosition?> sendInitialCameraUpdate() {
    final size = holder.size;
    if (size == null || size.width <= 0 || size.height <= 0) {
      return Future.value();
    }
    return syncCamera();
  }

  MarkerOverlayRendererInterface<GoogleMapActualMarker>
  createMarkerRenderer() => GoogleMapMarkerRenderer(holder: holder);

  MarkerEventControllerInterface<GoogleMapActualMarker>
  createMarkerEventController(
    StrategyMarkerController<GoogleMapActualMarker> controller,
  ) => DefaultMarkerEventController(controller);

  /// android-sdk の `registerMarkerEventController`。リスナーを引き継ぐ。
  void registerMarkerEventController(
    MarkerEventControllerInterface<GoogleMapActualMarker> controller,
  ) {
    if (controller is! DefaultMarkerEventController<GoogleMapActualMarker>) {
      return;
    }
    if (markerEventControllers.contains(controller)) return;
    markerEventControllers.add(controller);
    controller.setClickListener(markerClickListener);
    controller.setDragStartListener(markerDragStartListener);
    controller.setDragListener(markerDragListener);
    controller.setDragEndListener(markerDragEndListener);
    controller.setAnimateStartListener(markerAnimateStartListener);
    controller.setAnimateEndListener(markerAnimateEndListener);
  }

  /// Takes a group registered with [registerMarkerEventController] off the
  /// map. A Dart addition (see
  /// [MarkerRenderingSupport.unregisterMarkerEventController]).
  void unregisterMarkerEventController(
    MarkerEventControllerInterface<GoogleMapActualMarker> controller,
  ) {
    if (controller is! DefaultMarkerEventController<GoogleMapActualMarker>) {
      return;
    }
    if (!markerEventControllers.remove(controller)) return;
    final renderer = controller.renderer;
    if (renderer is GoogleMapMarkerRenderer &&
        !identical(renderer, markerController.renderer)) {
      renderer.removeAll();
      renderer.dispose();
    }
  }

  void onMarkerRenderingReady() => unawaited(sendInitialCameraUpdate());

  /// ネイティブのマーカークリック。
  ///
  /// Google Maps の `Marker` には clickable 相当の API が無く、マーカーをタップすると
  /// SDK がイベントを消費して地図のタップが発火しないため、他のオーバーレイ
  /// （polygon / polyline / circle は `consumeTapEvents: false` で地図のタップへ寄せている）
  /// と違い、ここだけネイティブのイベントを使わざるを得ない。
  ///
  /// 判断はコアの [NativeMarkerClickTargets.dispatchNativeMarkerClick] に一本化してある。
  bool onMarkerClick(gm.MarkerId marker) {
    if (_disposed) return false;
    return markerEventControllers.dispatchNativeMarkerClick(marker.value);
  }

  void onMarkerDragStart(gm.MarkerId marker, gm.LatLng position) {
    if (_disposed) return;
    for (final controller in markerEventControllers) {
      final entity = controller.getEntity(marker.value);
      if (entity == null) continue;
      _syncDraggedMarker(controller, entity, position);
      controller.dispatchDragStart(entity.state);
      return;
    }
  }

  void onMarkerDrag(gm.MarkerId marker, gm.LatLng position) {
    if (_disposed) return;
    for (final controller in markerEventControllers) {
      final entity = controller.getEntity(marker.value);
      if (entity == null) continue;
      _syncDraggedMarker(controller, entity, position);
      controller.dispatchDrag(entity.state);
      return;
    }
  }

  void onMarkerDragEnd(gm.MarkerId marker, gm.LatLng position) {
    if (_disposed) return;
    for (final controller in markerEventControllers) {
      final entity = controller.getEntity(marker.value);
      if (entity == null) continue;
      _syncDraggedMarker(controller, entity, position);
      controller.dispatchDragEnd(entity.state);
      // The main markers commit the final position once the drag ends (the
      // core skips updates while a marker is being dragged).
      if (identical(controller.renderer, markerController.renderer)) {
        unawaited(markerController.commitDrag(entity.state));
      }
      return;
    }
  }

  /// `entity.state.position = marker.position` of android-sdk. The native
  /// marker already sits there; the value the map store keeps follows so
  /// that later updates do not move it back.
  void _syncDraggedMarker(
    DefaultMarkerEventController<GoogleMapActualMarker> controller,
    MarkerEntityInterface<GoogleMapActualMarker> entity,
    gm.LatLng position,
  ) {
    final renderer = controller.renderer;
    if (renderer is GoogleMapMarkerRenderer) {
      renderer.followDraggedMarker(entity, position);
    }
    entity.state.position = position.toGeoPoint();
  }

  @override
  void destroy() {
    if (_disposed) return;
    _disposed = true;
    markerRenderingRegistration?.dispose();
    markerRenderingRegistration = null;
    for (final subscription in _subscriptions) {
      unawaited(subscription.cancel());
    }
    _subscriptions.clear();
    _cameraTick?.cancel();
    _cameraTick = null;
    for (final controller in markerEventControllers) {
      final renderer = controller.renderer;
      if (renderer is GoogleMapMarkerRenderer) renderer.dispose();
    }
    markerEventControllers.clear();
    _mapDesignTypeChangeListener = null;
    super.destroy();
  }
}
