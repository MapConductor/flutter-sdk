import '../marker/marker_animation_overlay.dart';
import 'dart:async';

import '../circle/circle.dart';
import '../circle/circle_controller.dart';
import '../circle/circle_tiler.dart';
import '../map/camera_restriction.dart';
import '../marker/strategy_marker_controller.dart';
import '../polygon/polygon_controller.dart';
import '../polygon/polygon_tiler.dart';
import '../polyline/polyline_controller.dart';
import '../polyline/polyline_tiler.dart';
import '../circle/circle_capable_interface.dart';
import '../groundimage/ground_image.dart';
import '../groundimage/ground_image_capable_interface.dart';
import '../marker/marker_event_host_interface.dart';
import '../marker/marker_draw_order.dart';
import '../marker/marker_draw_order_tracker.dart';
import '../marker/marker.dart';
import '../marker/marker_capable_interface.dart';
import '../polygon/polygon.dart';
import '../polygon/polygon_capable_interface.dart';
import '../polyline/polyline.dart';
import '../polyline/polyline_capable_interface.dart';
import '../raster/raster_layer.dart';
import '../raster/raster_layer_capable_interface.dart';
import '../raster/raster_layer_controller.dart';
import '../features/geo_point.dart';
import '../map/map_camera_position_base.dart';
import 'map_view_controller_interface.dart';
import 'on_camera_change_receiver_interface.dart';
import 'overlay_controller_interface.dart';
import 'overlay_hit_resolver.dart';
import 'overlay_kind.dart';

import '../events.dart';
export '../events.dart';

abstract class BaseMapViewController extends MapViewControllerInterface
    implements
        CircleCapableInterface,
        GroundImageCapableInterface,
        MarkerCapableInterface,
        PolygonCapableInterface,
        PolylineCapableInterface,
        RasterLayerCapableInterface {
  final _overlayControllers = <OverlayControllerInterface<Object?, Object?>>[];
  final _styleLoadedListeners = <void Function()>[];
  MapCameraPosition? _lastNotifiedCameraPosition;
  OnCameraMoveHandler? _cameraMoveStartCallback;
  OnCameraMoveHandler? _cameraMoveCallback;
  OnCameraMoveHandler? _cameraMoveEndCallback;
  OnMapEventHandler? _mapClickCallback;
  OnMapEventHandler? _mapLongClickCallback;
  late final _markerDrawOrder =
      MarkerDrawOrderTracker(onChanged: (frame) async {
    for (final receiver
        in _overlayControllers.whereType<MarkerDrawOrderReceiver>().toList()) {
      if (_destroyed) return;
      await receiver.onDrawOrderFrameChanged(frame);
    }
  });
  bool _styleLoaded = false;
  bool _destroyed = false;
  OnMapInitializedHandler? _mapInitializedCallback;
  bool _mapInitialized = false;
  bool _mapInitializedCallbackDelivered = false;

  void setMapInitializedListener(OnMapInitializedHandler? listener) {
    if (_destroyed) return;
    _mapInitializedCallback = listener;
    _deliverMapInitializedCallbackIfReady();
  }

  void notifyMapInitialized() {
    if (_destroyed) return;
    _mapInitialized = true;
    _deliverMapInitializedCallbackIfReady();
  }

  void _deliverMapInitializedCallbackIfReady() {
    final callback = _mapInitializedCallback;
    if (!_mapInitialized ||
        _mapInitializedCallbackDelivered ||
        callback == null) return;
    _mapInitializedCallbackDelivered = true;
    callback();
  }

  /// The restriction providers without a native camera-bounds API (HERE,
  /// ArcGIS, TomTom) clamp to. Providers with one override
  /// [setCameraRestriction] and apply it directly.
  CameraRestriction? _cameraRestriction;

  @override
  void setCameraRestriction(CameraRestriction? restriction) {
    _cameraRestriction =
        restriction == null || restriction.isEmpty ? null : restriction;
  }

  bool hasCameraRestriction() => _cameraRestriction != null;

  /// The corrected camera when [current] violates the [setCameraRestriction]
  /// restriction, or null. Zoom is the unified zoom. The bounds clamp the
  /// camera target. Differences below an epsilon are not corrected, so that
  /// reapplying cannot loop.
  MapCameraPosition? cameraRestrictionCorrection(MapCameraPosition current) {
    final restriction = _cameraRestriction;
    if (restriction == null) return null;

    var lat = current.position.latitude;
    var lng = current.position.longitude;
    var zoom = current.zoom;
    var changed = false;

    final min = restriction.minZoom;
    if (min != null && zoom < min - _ZOOM_EPS) {
      zoom = min;
      changed = true;
    }
    final max = restriction.maxZoom;
    if (max != null && zoom > max + _ZOOM_EPS) {
      zoom = max;
      changed = true;
    }

    final bounds = restriction.bounds;
    final sw = bounds?.southWest;
    final ne = bounds?.northEast;
    if (sw != null && ne != null) {
      final south = sw.latitude < ne.latitude ? sw.latitude : ne.latitude;
      final north = sw.latitude < ne.latitude ? ne.latitude : sw.latitude;
      final west = sw.longitude < ne.longitude ? sw.longitude : ne.longitude;
      final east = sw.longitude < ne.longitude ? ne.longitude : sw.longitude;
      final clampedLat = lat.clamp(south, north).toDouble();
      final clampedLng = lng.clamp(west, east).toDouble();
      if ((clampedLat - lat).abs() > _COORD_EPS) {
        lat = clampedLat;
        changed = true;
      }
      if ((clampedLng - lng).abs() > _COORD_EPS) {
        lng = clampedLng;
        changed = true;
      }
    }

    if (!changed) return null;
    return current.copy(
        position: GeoPoint.fromLatLong(lat, lng), zoom: zoom);
  }

  // Tolerance in unified zoom below which nothing is corrected.
  static const _ZOOM_EPS = 1e-3;

  // Tolerance in degrees.
  static const _COORD_EPS = 1e-7;

  void setCameraMoveStartListener(OnCameraMoveHandler? listener) =>
      _cameraMoveStartCallback = listener;
  void setCameraMoveListener(OnCameraMoveHandler? listener) =>
      _cameraMoveCallback = listener;
  void setCameraMoveEndListener(OnCameraMoveHandler? listener) =>
      _cameraMoveEndCallback = listener;
  void setMapClickListener(OnMapEventHandler? listener) =>
      _mapClickCallback = listener;
  void setMapLongClickListener(OnMapEventHandler? listener) =>
      _mapLongClickCallback = listener;

  @override
  void registerOverlayController(
      OverlayControllerInterface<Object?, Object?> controller) {
    if (_destroyed) throw StateError('Map controller is destroyed');
    if (_overlayControllers.contains(controller)) return;
    _overlayControllers.add(controller);
    final frame = _markerDrawOrder.frame;
    if (controller is MarkerDrawOrderReceiver &&
        frame != MarkerDrawOrderFrame.NorthUp) {
      final receiver = controller as MarkerDrawOrderReceiver;
      unawaited(
          Future<void>.sync(() => receiver.onDrawOrderFrameChanged(frame)));
    }
    final camera = _lastNotifiedCameraPosition;
    if (camera != null && controller is OnCameraChangeReceiverInterface) {
      final receiver = controller as OnCameraChangeReceiverInterface;
      unawaited(Future<void>.sync(() => receiver.onCameraChanged(camera)));
    }
  }

  /// Removes [controller] registered with [registerOverlayController] and
  /// destroys it. A Dart addition: android-sdk never unregisters, but a
  /// Flutter extension (a cluster group) leaves the map when a rebuild stops
  /// declaring it.
  void unregisterOverlayController(
      OverlayControllerInterface<Object?, Object?> controller) {
    if (!_overlayControllers.remove(controller)) return;
    controller.destroy();
  }

  /// Clears every registered [StrategyMarkerController] (markers drawn by a
  /// strategy such as clustering). Providers call it from `clearOverlays()`:
  /// extension modules register these, so the provider does not hold them.
  Future<void> clearStrategyMarkerControllers() async {
    for (final controller in _overlayControllers
        .whereType<StrategyMarkerController<Object?>>()
        .toList()) {
      await controller.clear();
    }
  }

  Future<void> notifyMapCameraPosition(
      MapCameraPosition mapCameraPosition) async {
    if (_destroyed) return;
    _lastNotifiedCameraPosition = mapCameraPosition;
    _markerDrawOrder.onCameraChanged(mapCameraPosition);
    for (final receiver in _overlayControllers
        .whereType<OnCameraChangeReceiverInterface>()
        .toList()) {
      if (_destroyed) return;
      await receiver.onCameraChanged(mapCameraPosition);
    }
    if (!_destroyed) _cameraMoveCallback?.call(mapCameraPosition);
  }

  void notifyCameraMoveStart(MapCameraPosition camera) =>
      _cameraMoveStartCallback?.call(camera);
  void notifyCameraMoveEnd(MapCameraPosition camera) =>
      _cameraMoveEndCallback?.call(camera);

  List<OverlayKind> get overlayCascadeOrder =>
      OverlayHitResolver.CANONICAL_ORDER;

  bool dispatchMarkerTap(GeoPointInterface position) => false;

  /// Providers that can use synchronous projection may forward marker taps here.
  bool dispatchGeoMarkerClick(GeoPointInterface position) {
    for (final controller in overlayControllersOf(OverlayKind.Marker)
        .whereType<MarkerEventHostInterface<Object?>>()) {
      final marker = controller.findClickable(position);
      if (marker != null) {
        controller.dispatchClick(marker.state);
        return true;
      }
    }
    return false;
  }

  bool dispatchOverlayTap(GeoPointInterface position) {
    final hit = OverlayHitResolver.resolve(_overlayControllers, position,
        order: overlayCascadeOrder);
    if (hit == null) return false;
    hit.dispatch();
    return true;
  }

  bool dispatchTap(GeoPointInterface position) {
    if (!dispatchMarkerTap(position) && !dispatchOverlayTap(position)) {
      emitMapClick(GeoPoint.from(position));
    }
    return true;
  }

  void emitMapClick(GeoPoint point) => _mapClickCallback?.call(point);
  void emitMapLongClick(GeoPoint point) => _mapLongClickCallback?.call(point);

  /// The primary controller of this kind (the first registered).
  OverlayControllerInterface<StateType, Object?>?
      primaryOverlayController<StateType extends Object>(OverlayKind kind) {
    for (final controller in _overlayControllers) {
      if (controller is SlottedOverlayController<Object?, Object?> &&
          controller.kind == kind) {
        return controller is OverlayControllerInterface<StateType, Object?>
            ? controller as OverlayControllerInterface<StateType, Object?>
            : null;
      }
    }
    return null;
  }

  /// Every controller registered for this kind.
  List<OverlayControllerInterface<Object?, Object?>> overlayControllersOf(
          OverlayKind kind) =>
      _overlayControllers
          .where((controller) =>
              controller is SlottedOverlayController<Object?, Object?> &&
              controller.kind == kind)
          .toList();

  /// The tilers of this map's circle controllers, for CircleOverlay's
  /// per-map options.
  List<CircleTiler> circleTilers() => overlayControllersOf(OverlayKind.Circle)
      .whereType<CircleController<Object?>>()
      .map((it) => it.tiler)
      .whereType<CircleTiler>()
      .toList();

  /// The tilers of this map's polygon controllers.
  List<PolygonTiler> polygonTilers() =>
      overlayControllersOf(OverlayKind.Polygon)
          .whereType<PolygonController<Object?>>()
          .map((it) => it.tiler)
          .whereType<PolygonTiler>()
          .toList();

  /// The tilers of this map's polyline controllers, for PolylineOverlay's
  /// per-map options.
  List<PolylineTiler> polylineTilers() =>
      overlayControllersOf(OverlayKind.Polyline)
          .whereType<PolylineController<Object?>>()
          .map((it) => it.tiler)
          .whereType<PolylineTiler>()
          .toList();

  /// Whether any controller of [kind] has this id. Walks the controllers
  /// directly without building lists.
  bool hasOverlay(OverlayKind kind, String id) => _overlayControllers.any(
      (it) =>
          it is SlottedOverlayController<Object?, Object?> &&
          it.kind == kind &&
          it.has(id));

  @override
  Future<void> clearOverlays() async {
    for (final controller in _overlayControllers.toList()) {
      if (controller is SlottedOverlayController<Object?, Object?>)
        await controller.clear();
    }
  }

  Future<void> mountRasterLayer(RasterLayerState state) async {
    for (final controller in overlayControllersOf(OverlayKind.RasterLayer)
        .whereType<RasterLayerController<Object?>>()) {
      await controller.upsert(state);
    }
  }

  Future<void> unmountRasterLayer(String id) async {
    for (final controller in overlayControllersOf(OverlayKind.RasterLayer)
        .whereType<RasterLayerController<Object?>>()) {
      await controller.removeById(id);
    }
  }

  void Function() addStyleLoadedListener(void Function() block) {
    _styleLoadedListeners.add(block);
    if (_styleLoaded) block();
    return () => _styleLoadedListeners.remove(block);
  }

  void notifyStyleLoaded() {
    if (_destroyed) return;
    _styleLoaded = true;
    for (final listener in _styleLoadedListeners.toList()) {
      listener();
    }
  }

  @override
  void destroy() {
    if (_destroyed) return;
    _destroyed = true;
    _mapInitializedCallback = null;
    _markerDrawOrder.dispose();
    for (final controller in _overlayControllers) {
      controller.destroy();
    }
    _overlayControllers.clear();
    _styleLoadedListeners.clear();
    _lastNotifiedCameraPosition = null;
    _cameraMoveStartCallback = null;
    _cameraMoveCallback = null;
    _cameraMoveEndCallback = null;
    _mapClickCallback = null;
    _mapLongClickCallback = null;
  }

  @override
  Future<void> compositionCircles(List<CircleState> data) async {
    await primaryOverlayController<CircleState>(OverlayKind.Circle)?.add(data);
  }

  @override
  Future<void> updateCircle(CircleState state) async {
    await primaryOverlayController<CircleState>(OverlayKind.Circle)
        ?.update(state);
  }

  @override
  bool hasCircle(CircleState state) => hasOverlay(OverlayKind.Circle, state.id);

  @override
  void setOnCircleClickListener(OnCircleEventHandler? listener) {
    primaryOverlayController<CircleState>(OverlayKind.Circle)
        ?.setClickListenerAny(listener);
  }

  @override
  Future<void> compositionGroundImages(List<GroundImageState> data) async {
    await primaryOverlayController<GroundImageState>(OverlayKind.GroundImage)
        ?.add(data);
  }

  @override
  Future<void> updateGroundImage(GroundImageState state) async {
    await primaryOverlayController<GroundImageState>(OverlayKind.GroundImage)
        ?.update(state);
  }

  @override
  bool hasGroundImage(GroundImageState state) =>
      hasOverlay(OverlayKind.GroundImage, state.id);

  @override
  void setOnGroundImageClickListener(OnGroundImageEventHandler? listener) {
    primaryOverlayController<GroundImageState>(OverlayKind.GroundImage)
        ?.setClickListenerAny(listener);
  }

  @override
  void setMarkerAnimationOverlayHost(MarkerAnimationOverlayHost? host) {}

  @override
  Future<void> compositionMarkers(List<MarkerState> data) async {
    await primaryOverlayController<MarkerState>(OverlayKind.Marker)?.add(data);
  }

  @override
  Future<void> updateMarker(MarkerState state) async {
    await primaryOverlayController<MarkerState>(OverlayKind.Marker)
        ?.update(state);
  }

  @override
  bool hasMarker(MarkerState state) => hasOverlay(OverlayKind.Marker, state.id);

  @override
  void setOnMarkerDragStart(OnMarkerEventHandler? listener) {
    final controller =
        primaryOverlayController<MarkerState>(OverlayKind.Marker);
    if (controller is MarkerEventHostInterface<Object?>) {
      (controller as MarkerEventHostInterface<Object?>).dragStartListener =
          listener;
    }
  }

  @override
  void setOnMarkerDrag(OnMarkerEventHandler? listener) {
    final controller =
        primaryOverlayController<MarkerState>(OverlayKind.Marker);
    if (controller is MarkerEventHostInterface<Object?>) {
      (controller as MarkerEventHostInterface<Object?>).dragListener = listener;
    }
  }

  @override
  void setOnMarkerDragEnd(OnMarkerEventHandler? listener) {
    final controller =
        primaryOverlayController<MarkerState>(OverlayKind.Marker);
    if (controller is MarkerEventHostInterface<Object?>) {
      (controller as MarkerEventHostInterface<Object?>).dragEndListener =
          listener;
    }
  }

  @override
  void setOnMarkerAnimateStart(OnMarkerEventHandler? listener) {
    final controller =
        primaryOverlayController<MarkerState>(OverlayKind.Marker);
    if (controller is MarkerEventHostInterface<Object?>) {
      (controller as MarkerEventHostInterface<Object?>).animateStartListener =
          listener;
    }
  }

  @override
  void setOnMarkerAnimateEnd(OnMarkerEventHandler? listener) {
    final controller =
        primaryOverlayController<MarkerState>(OverlayKind.Marker);
    if (controller is MarkerEventHostInterface<Object?>) {
      (controller as MarkerEventHostInterface<Object?>).animateEndListener =
          listener;
    }
  }

  @override
  void setOnMarkerClickListener(OnMarkerEventHandler? listener) {
    primaryOverlayController<MarkerState>(OverlayKind.Marker)
        ?.setClickListenerAny(listener);
  }

  @override
  Future<void> compositionPolygons(List<PolygonState> data) async {
    await primaryOverlayController<PolygonState>(OverlayKind.Polygon)
        ?.add(data);
  }

  @override
  Future<void> updatePolygon(PolygonState state) async {
    await primaryOverlayController<PolygonState>(OverlayKind.Polygon)
        ?.update(state);
  }

  @override
  bool hasPolygon(PolygonState state) =>
      hasOverlay(OverlayKind.Polygon, state.id);

  @override
  void setOnPolygonClickListener(OnPolygonEventHandler? listener) {
    primaryOverlayController<PolygonState>(OverlayKind.Polygon)
        ?.setClickListenerAny(listener);
  }

  @override
  Future<void> compositionPolylines(List<PolylineState> data) async {
    await primaryOverlayController<PolylineState>(OverlayKind.Polyline)
        ?.add(data);
  }

  @override
  Future<void> updatePolyline(PolylineState state) async {
    await primaryOverlayController<PolylineState>(OverlayKind.Polyline)
        ?.update(state);
  }

  @override
  bool hasPolyline(PolylineState state) =>
      hasOverlay(OverlayKind.Polyline, state.id);

  @override
  void setOnPolylineClickListener(OnPolylineEventHandler? listener) {
    primaryOverlayController<PolylineState>(OverlayKind.Polyline)
        ?.setClickListenerAny(listener);
  }

  @override
  Future<void> compositionRasterLayers(List<RasterLayerState> data) async {
    await primaryOverlayController<RasterLayerState>(OverlayKind.RasterLayer)
        ?.add(data);
  }

  @override
  Future<void> updateRasterLayer(RasterLayerState state) async {
    await primaryOverlayController<RasterLayerState>(OverlayKind.RasterLayer)
        ?.update(state);
  }

  @override
  bool hasRasterLayer(RasterLayerState state) =>
      hasOverlay(OverlayKind.RasterLayer, state.id);
}
