import '../marker/marker_animation_overlay.dart';
import 'dart:async';

import '../circle/circle.dart';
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

  Future<void> notifyCameraPositionChanged(MapCameraPosition camera) async {
    if (_destroyed) return;
    _lastNotifiedCameraPosition = camera;
    _markerDrawOrder.onCameraChanged(camera);
    for (final receiver in _overlayControllers
        .whereType<OnCameraChangeReceiverInterface>()
        .toList()) {
      if (_destroyed) return;
      await receiver.onCameraChanged(camera);
    }
    if (!_destroyed) _cameraMoveCallback?.call(camera);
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

  Iterable<SlottedOverlayController<Object?, Object?>> overlayControllersOf(
          OverlayKind kind) =>
      _overlayControllers
          .whereType<SlottedOverlayController<Object?, Object?>>()
          .where((controller) => controller.kind == kind);

  OverlayControllerInterface<S, Object?>? primaryOverlayController<S>(
      OverlayKind kind) {
    for (final controller in overlayControllersOf(kind)) {
      if (controller is OverlayControllerInterface<S, Object?>)
        return controller as OverlayControllerInterface<S, Object?>;
    }
    return null;
  }

  bool hasOverlay(OverlayKind kind, String id) =>
      overlayControllersOf(kind).any((controller) => controller.has(id));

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
