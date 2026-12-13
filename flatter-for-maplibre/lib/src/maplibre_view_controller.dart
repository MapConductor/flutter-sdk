import 'dart:async';
import 'dart:math' as math;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

import 'maplibre_default_marker_icon.dart';
import 'groundimage/maplibre_ground_image_overlay_renderer.dart';
import 'groundimage/maplibre_ground_image_controller.dart';
import 'geo_rect_bounds.dart';
import 'maplibre_design.dart';
import 'zoom/zoom_altitude_converter.dart';
import 'maplibre_view_controller_interface.dart';
import 'maplibre_map_view_holder.dart';
import 'marker/maplibre_marker_overlay_renderer.dart';
import 'marker/maplibre_marker_controller.dart';
import 'maplibre_overlay_stacking.dart';
import 'raster/maplibre_raster_layer_overlay_renderer.dart';
import 'maplibre_shape_overlay_renderer.dart';
import 'maplibre_map_view.dart'
    show
        getMarkerController,
        getPolylineController,
        getPolygonController,
        getCircleController,
        getRasterLayerController,
        getGroundImageController;

export 'marker/maplibre_marker_controller.dart';

export 'maplibre_view_controller_interface.dart';
part 'map_camera_position.dart';
part 'maplibre_view_controller_style.dart';
part 'maplibre_view_controller_camera.dart';
part 'maplibre_view_controller_gestures.dart';

String _uuid() {
  final random = math.Random();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

typedef MapLibreDesignTypeChangeHandler =
    void Function(MapLibreMapDesignTypeInterface value);

abstract class _MapLibreControllerBase extends BaseMapViewController
    implements MapLibreViewControllerInterface {
  _MapLibreControllerBase(
    ml.MapLibreMapController map,
    double initialTilt,
    this.onUISettings,
    this.onCameraRestriction,
    this.onDesignRequested,
  ) : holder = MapLibreMapViewHolder(map),
      _logicalTilt = initialTilt;
  final MapLibreDesignTypeChangeHandler? onDesignRequested;
  @override
  final MapLibreMapViewHolder holder;
  ml.MapLibreMapController get map => holder.map;
  final void Function(MapUISettings)? onUISettings;
  final void Function(CameraRestriction?)? onCameraRestriction;
  late final MapLibreMarkerController markers;
  late final MapLibreMarkerOverlayRenderer _markerRenderer;
  late final MapLibreCircleOverlayRenderer _circles;
  late final MapLibrePolygonCompositeRenderer _polygons;
  late final MapLibrePolylineOverlayRenderer _lines;
  late final MapLibreGroundImageOverlayRenderer _ground;
  late final MapLibreGroundImageController _groundController;
  late final MapLibreRasterLayerOverlayRenderer _rasters;
  late final MapLibrePolygonController _polygonController;
  final Set<int> _polygonZLayers = {};
  final _styleLock = Mutex();

  /// The main marker controller's and every strategy group's (clustering)
  /// event controllers, in registration order: android-sdk's
  /// `markerEventControllers`. Taps, hit tests and feature drags go through
  /// all of them.
  final markerEventControllers =
      <DefaultMarkerEventController<MapLibreActualMarker>>[];
  OnMarkerEventHandler? _markerClickListener;
  OnMarkerEventHandler? _markerDragStartListener;
  OnMarkerEventHandler? _markerDragListener;
  OnMarkerEventHandler? _markerDragEndListener;
  OnMarkerEventHandler? _markerAnimateStartListener;
  OnMarkerEventHandler? _markerAnimateEndListener;
  /// The [MarkerRenderingSupportKey] registration made by
  /// [createMapLibreViewController]; disposed with the controller.
  MapServiceRegistration? markerRenderingRegistration;
  MapPaddings _padding = MapPaddings.Zeros;
  double _logicalTilt;
  bool _disposed = false;
  int _cameraRevision = 0;
}

class MapLibreViewController extends _MapLibreControllerBase
    with
        _MapLibreViewControllerCamera,
        _MapLibreViewControllerGestures,
        _MapLibreViewControllerStyle {
  Future<MapCameraPosition?> sendInitialCameraUpdate() {
    notifyMapInitialized();
    return syncCamera(idle: true);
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
  void setCameraRestriction(CameraRestriction? restriction) =>
      handleCameraRestriction(restriction);

  @override
  void setMapDesignTypeChangeListener(
    MapLibreDesignTypeChangeHandler listener,
  ) {
    _designListener = listener;
  }

  @override
  void setMapDesignType(MapLibreMapDesignTypeInterface value) {
    if (_disposed) return;
    final apply = onDesignRequested;
    if (apply != null) {
      apply(value);
    } else {
      unawaited(map.setStyle(value.styleJsonURL));
    }
    _designListener?.call(value);
  }

  @override
  void setMarkerAnimationOverlayHost(MarkerAnimationOverlayHost? host) {
    _markerRenderer.animationOverlayHost = host;
  }

  MapLibreViewController({
    required ml.MapLibreMapController map,
    MarkerIconInterface defaultMarkerIcon = const MapLibreDefaultMarkerIcon(),
    MarkerTilingOptions markerTiling = MarkerTilingOptions.Default,
    CircleTilingOptions circleTiling = CircleTilingOptions.Default,
    PolygonTilingOptions polygonTiling = PolygonTilingOptions.Default,
    PolylineTilingOptions polylineTiling = PolylineTilingOptions.Default,
    LocalTileServer? tileServer,
    double initialTilt = 0,
    void Function(MapUISettings)? onUISettings,
    void Function(CameraRestriction?)? onCameraRestriction,
    MapLibreDesignTypeChangeHandler? onDesignRequested,
  }) : super(
         map,
         initialTilt,
         onUISettings,
         onCameraRestriction,
         onDesignRequested,
       ) {
    markers = getMarkerController(
      holder,
      markerTiling,
      defaultMarkerIcon: defaultMarkerIcon,
      tileServer: tileServer,
    );
    _markerRenderer = markers.renderer as MapLibreMarkerOverlayRenderer;
    final lines = getPolylineController(holder);
    _lines = lines.renderer;
    final polygons = _polygonController = getPolygonController(holder);
    _polygons = polygons.renderer;
    final circles = getCircleController(holder);
    _circles = circles.renderer;
    final ground = getGroundImageController(holder);
    _ground = ground.renderer;
    _groundController = ground;
    final rasters = getRasterLayerController(holder);
    _rasters = rasters.renderer;
    markers.setRasterLayerCallback(
      MarkerTileRasterLayerCallback((layer) async {
        if (_disposed) return;
        if (layer == null) {
          await unmountRasterLayer('marker-tiles');
        } else {
          await mountRasterLayer(layer);
        }
      }),
    );
    if (tileServer != null) {
      circles.tiler = CircleTiler(server: tileServer, options: circleTiling)
        ..onTemplate = (template, size) =>
            _mountTiles(CIRCLE_TILE_LAYER_ID, template, size);
      polygons.tiler = PolygonTiler(server: tileServer, options: polygonTiling)
        ..onTemplate = (template, size) =>
            _mountTiles(POLYGON_TILE_LAYER_ID, template, size);
      lines.tiler = PolylineTiler(server: tileServer, options: polylineTiling)
        ..onTemplate = (template, size) =>
            _mountTiles(POLYLINE_TILE_LAYER_ID, template, size);
    }
    for (final controller in <OverlayControllerInterface<Object?, Object?>>[
      rasters,
      ground,
      circles,
      polygons,
      lines,
      markers,
    ]) {
      registerOverlayController(controller);
    }
    registerMarkerEventController(DefaultMarkerEventController(markers));
    map.onFeatureDrag.add(_onFeatureDrag);
  }

  @override
  void setOnMarkerDragStart(OnMarkerEventHandler? listener) {
    _markerDragStartListener = listener;
    for (final controller in markerEventControllers) {
      controller.setDragStartListener(listener);
    }
  }

  @override
  void setOnMarkerDrag(OnMarkerEventHandler? listener) {
    _markerDragListener = listener;
    for (final controller in markerEventControllers) {
      controller.setDragListener(listener);
    }
  }

  @override
  void setOnMarkerDragEnd(OnMarkerEventHandler? listener) {
    _markerDragEndListener = listener;
    for (final controller in markerEventControllers) {
      controller.setDragEndListener(listener);
    }
  }

  @override
  void setOnMarkerAnimateStart(OnMarkerEventHandler? listener) {
    _markerAnimateStartListener = listener;
    for (final controller in markerEventControllers) {
      controller.setAnimateStartListener(listener);
    }
  }

  @override
  void setOnMarkerAnimateEnd(OnMarkerEventHandler? listener) {
    _markerAnimateEndListener = listener;
    for (final controller in markerEventControllers) {
      controller.setAnimateEndListener(listener);
    }
  }

  @override
  void setOnMarkerClickListener(OnMarkerEventHandler? listener) {
    _markerClickListener = listener;
    for (final controller in markerEventControllers) {
      controller.setClickListener(listener);
    }
  }

  @override
  Future<void> clearOverlays() async {
    await super.clearOverlays();
    // 拡張モジュール（クラスタリングなど）が登録した Strategy のマーカーも消す。
    // (The base clears every slotted controller already; this keeps the
    // android-sdk call.)
    await clearStrategyMarkerControllers();
  }

  /// android-sdk の `registerMarkerEventController`。リスナーを引き継ぎ、
  /// スタイルが載っていればグループの層を足して描き直す。
  void registerMarkerEventController(
    MarkerEventControllerInterface<MapLibreActualMarker> controller,
  ) {
    if (controller is! DefaultMarkerEventController<MapLibreActualMarker>) {
      return;
    }
    if (markerEventControllers.contains(controller)) return;
    markerEventControllers.add(controller);
    controller.setClickListener(_markerClickListener);
    controller.setDragStartListener(_markerDragStartListener);
    controller.setDragListener(_markerDragListener);
    controller.setDragEndListener(_markerDragEndListener);
    controller.setAnimateStartListener(_markerAnimateStartListener);
    controller.setAnimateEndListener(_markerAnimateEndListener);

    final renderer = controller.renderer as MapLibreMarkerOverlayRenderer;
    if (identical(renderer, _markerRenderer)) return;
    unawaited(
      _styleLock.withLock(() async {
        if (_disposed || !holder.styleLoaded) return;
        if (!markerEventControllers.contains(controller)) return;
        await _addMarkerGroupLayers(renderer);
      }),
    );
  }

  /// Takes a group registered with [registerMarkerEventController] off the
  /// map: its event controller, layers and sources. A Dart addition (see
  /// [MarkerRenderingSupport.unregisterMarkerEventController]).
  Future<void> unregisterMarkerEventController(
    MarkerEventControllerInterface<MapLibreActualMarker> controller,
  ) async {
    if (controller is! DefaultMarkerEventController<MapLibreActualMarker>) {
      return;
    }
    if (!markerEventControllers.remove(controller)) return;
    final renderer = controller.renderer as MapLibreMarkerOverlayRenderer;
    if (identical(renderer, _markerRenderer)) return;
    if (identical(_activeDragController, controller)) {
      _activeDragController = null;
      _dragging = null;
    }
    renderer.dispose();
    await _styleLock.withLock(() async {
      if (_disposed) return;
      await MapLibreOverlayStacking.remove(map, renderer.dragLayer.layerId);
      await MapLibreOverlayStacking.remove(map, renderer.markerLayer.layerId);
      for (final source in [
        renderer.dragLayer.sourceId,
        renderer.markerLayer.sourceId,
      ]) {
        try {
          await map.removeSource(source);
        } catch (_) {
          // Not on this style.
        }
      }
    });
  }

  /// android-sdk の `createMarkerRenderer`。グループごとに専用のソースと層
  /// （通常とドラッグ）を持つレンダラを作る。
  MarkerOverlayRendererInterface<MapLibreActualMarker> createMarkerRenderer(
    MarkerRenderingStrategyInterface<MapLibreActualMarker> strategy,
  ) {
    final groupId = _uuid();
    final markerLayer = MarkerLayer(
      sourceId: 'markers-source-$groupId',
      layerId: 'markers-layer-$groupId',
    );
    final dragLayer = MarkerDragLayer(
      sourceId: 'marker-drag-source-$groupId',
      layerId: 'marker-drag-layer-$groupId',
    );
    return MapLibreMarkerOverlayRenderer(
      holder: holder,
      markerManager: strategy.markerManager,
      markerLayer: markerLayer,
      dragLayer: dragLayer,
    );
  }

  MarkerEventControllerInterface<MapLibreActualMarker>
  createMarkerEventController(
    StrategyMarkerController<MapLibreActualMarker> controller,
    MarkerOverlayRendererInterface<MapLibreActualMarker> renderer,
  ) => DefaultMarkerEventController(controller);

  @override
  void destroy() {
    if (_disposed) return;
    _disposed = true;
    markerRenderingRegistration?.dispose();
    markerRenderingRegistration = null;
    for (final controller in markerEventControllers) {
      final renderer = controller.renderer;
      if (renderer is MapLibreMarkerOverlayRenderer) renderer.dispose();
    }
    markerEventControllers.clear();
    map.onFeatureDrag.remove(_onFeatureDrag);
    _designListener = null;
    super.destroy();
  }
}
