import 'dart:async';

import 'package:flutter/services.dart' show PlatformException;

import 'package:flatter_sdk_widgets/flatter_sdk_widgets.dart';
import 'package:flutter/widgets.dart' as fw;
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

import 'maplibre_default_marker_icon.dart';
import 'maplibre_map_view_holder.dart';
import 'maplibre_view_controller.dart';
import 'web/maplibre_web_protocols_stub.dart'
    if (dart.library.js_interop) 'web/maplibre_web_protocols.dart';
import 'maplibre_shape_overlay_renderer.dart';
import 'groundimage/maplibre_ground_image_controller.dart';
import 'groundimage/maplibre_ground_image_overlay_renderer.dart';
import 'marker/maplibre_marker_overlay_renderer.dart';
import 'raster/maplibre_raster_layer_controller.dart';
import 'raster/maplibre_raster_layer_overlay_renderer.dart';
import 'maplibre_style_mutation_target.dart';
import 'maplibre_view_state.dart';
import 'geo_rect_bounds.dart';
import 'zoom/zoom_altitude_converter.dart';
import 'maplibre_map_view_scope.dart';

class MapLibreMapView extends fw.StatefulWidget {
  const MapLibreMapView({
    super.key,
    required this.state,
    this.restorationId,
    this.onMapReady,
    this.content,
    this.style,
    this.onDiagnostics,
    this.onCameraChanged,
    this.onError,
    this.defaultMarkerIcon = const MapLibreDefaultMarkerIcon(),
    this.markerTiling = MarkerTilingOptions.Default,
    this.circleTiling = CircleTilingOptions.Default,
    this.polygonTiling = PolygonTilingOptions.Default,
    this.polylineTiling = PolylineTilingOptions.Default,
    this.enableLocalTiles = true,
  });

  final MapLibreViewState state;
  final String? restorationId;
  final MapViewStyle? style;
  final void Function(List<String>)? onDiagnostics;

  /// Owns the full overlay collection when provided.
  final void Function(MapLibreMapViewScope)? content;
  final FutureOr<void> Function(MapLibreViewController)? onMapReady;
  final void Function(MapCameraPosition)? onCameraChanged;
  final void Function(Object, StackTrace)? onError;
  final MarkerIconInterface defaultMarkerIcon;
  final MarkerTilingOptions markerTiling;
  final CircleTilingOptions circleTiling;
  final PolygonTilingOptions polygonTiling;
  final PolylineTilingOptions polylineTiling;
  final bool enableLocalTiles;

  @override
  fw.State<MapLibreMapView> createState() => _MapLibreMapViewState();
}

class _MapLibreMapViewState extends fw.State<MapLibreMapView>
    with fw.RestorationMixin {
  static const _saver = MapLibreMapViewSaver();
  final _saved = fw.RestorableStringN(null);

  @override
  String? get restorationId => widget.restorationId;

  @override
  void restoreState(fw.RestorationBucket? oldBucket, bool initialRestore) {
    registerForRestoration(_saved, 'map');
    final encoded = _saved.value;
    if (encoded == null) {
      _saveState();
      return;
    }
    final restored = _saver.restore(encoded);
    if (restored.id != widget.state.id) return;
    widget.state.uiSettings = restored.uiSettings;
    widget.state.updateCameraPosition(restored.cameraPosition);
    widget.state.mapDesignType = restored.mapDesignType;
    if (_announced) _controller?.moveCamera(restored.cameraPosition);
  }

  void _saveState() {
    if (restorationId != null && bucket != null) {
      _saved.value = _saver.save(widget.state);
    }
  }

  MapLibreViewController? _controller;
  Future<MapLibreViewController?>? _creating;
  LocalTileServer? _server;
  CameraRestriction? _restriction;
  Size? _size;
  bool _announced = false;
  int _styleEpoch = 0;
  String? _loadedStyle;
  Timer? _cameraTick;

  /// What [MapLibreMapView.content] declares, collected per overlay kind and
  /// rendered through [_binder] while a style is loaded.
  final _scope = MapLibreMapViewScope();
  late final _binder = MapViewBinder(_scope, onError: _report);

  /// The content's bubbles on screen, and the attributions to show.
  final _bubbles = InfoBubbleLayerHost();
  final _attributions = MapAttributions();
  void _updateAttributions() => _attributions.update(
        design: widget.state.mapDesignType,
        rasterLayers: _scope.rasterLayerCollector.flow.value.values,
        camera: widget.state.cameraPosition,
      );
  final _styleEffect = MapViewStyleEffect();
  void _applyStyle() {
    if (mounted && _announced)
      _styleEffect.apply(
        state: widget.state,
        controller: _controller,
        style: widget.style,
        onDiagnostics: widget.onDiagnostics,
      );
  }

  MapServiceRegistration? _styleRegistration;
  MapLibreStyleMutationTarget? _styleTarget;
  StyleMutationStore? _styleStore;

  @override
  void initState() {
    super.initState();
    widget.state.designChanged.addListener(_designChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final view = fw.View.of(context);
    final media = fw.MediaQuery.maybeOf(context);
    final scaler = media?.textScaler ?? fw.TextScaler.noScaling;
    final density = media?.devicePixelRatio ?? view.devicePixelRatio;
    final size = media == null ? view.physicalSize : media.size * density;
    ResourceProvider.init(
      DisplayMetrics(
        density: density,
        fontScale: scaler.scale(16) / 16,
        scaleText: scaler.scale,
        widthPixels: size.width.round(),
        heightPixels: size.height.round(),
      ),
    );
  }

  void _designChanged() {
    if (_loadedStyle != widget.state.mapDesignType.styleJsonURL) {
      _styleTarget?.invalidate();
      // Overlays render again once the new style is in (_onStyle).
      _binder.unbindOverlays();
      // The new style replaces the current one from here on, as android-sdk
      // sees `map.style` go null on setStyle: overlays wait for restoreStyle
      // instead of touching a style that is going away (maplibre_gl's web
      // implementation refuses every call then with STYLE_NOT_READY).
      _controller?.holder.styleLoaded = false;
    }
    _saveState();
    _updateAttributions();
    if (mounted) setState(() {});
  }

  void _registerStyleService() {
    _styleRegistration?.dispose();
    final store = _styleStore;
    if (store != null) {
      _styleRegistration = widget.state.serviceRegistry.register(
        VectorStyleMutationSupportKey,
        store,
      );
    }
  }

  void _report(Object error, StackTrace stack) {
    if (!mounted) return;
    final handler = widget.onError;
    if (handler != null) {
      handler(error, stack);
    } else {
      fw.FlutterError.reportError(
        fw.FlutterErrorDetails(exception: error, stack: stack),
      );
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (error, stack) {
      _report(error, stack);
    }
  }

  Future<MapLibreViewController?> _create(
    ml.MapLibreMapController native,
  ) async {
    // Web: local tiles and header-bearing rasters load through maplibre
    // protocols, which must exist before the first source uses them.
    ensureMapLibreWebProtocols();
    if (widget.enableLocalTiles) {
      final server = await LocalTileServer.startServer();
      if (!mounted) {
        await server.stop();
        return null;
      }
      _server = server;
    }
    if (!mounted) return null;
    final requested = widget.defaultMarkerIcon;
    final defaultIcon = requested is MapLibreDefaultMarkerIcon
        ? await DefaultMarkerIcon().ready
        : requested is RasterizedMarkerIcon
        ? await requested.ready
        : requested;
    if (!mounted) return null;
    final controller = createMapLibreViewController(
      native,
      serviceRegistry: widget.state.serviceRegistry,
      onDesignRequested: (design) {
        if (mounted) widget.state.onMapDesignTypeChange(design);
      },
      defaultMarkerIcon: defaultIcon,
      tileServer: _server,
      markerTiling: widget.markerTiling,
      circleTiling: widget.circleTiling,
      polygonTiling: widget.polygonTiling,
      polylineTiling: widget.polylineTiling,
      initialTilt: widget.state.cameraPosition.tilt,
      onUISettings: (settings) {
        if (mounted) setState(() => widget.state.uiSettings = settings);
      },
      onCameraRestriction: (restriction) {
        if (mounted) setState(() => _restriction = restriction);
      },
    );
    controller.holder.size = _size;
    _controller = controller;
    final target = MapLibreStyleMutationTarget(native, onError: _report);
    _styleTarget = target;
    _styleStore = StyleMutationStore(
      (mutations) => applyStyleMutations(target, mutations),
    );
    _registerStyleService();
    return controller;
  }

  void _onStyle() {
    final epoch = ++_styleEpoch;
    final style = widget.state.mapDesignType.styleJsonURL;
    _loadedStyle = null;
    unawaited(
      _run(() async {
        final controller = await _creating;
        if (controller == null || !mounted || epoch != _styleEpoch) return;
        // On iOS the style callback can precede native layer availability.
        for (var attempt = 0; ; attempt++) {
          try {
            await controller.restoreStyle(notify: false);
            break;
          } on PlatformException catch (error) {
            if (error.code != 'STYLE_NOT_READY' || attempt >= 10) rethrow;
            await Future<void>.delayed(const Duration(milliseconds: 100));
            if (!mounted || epoch != _styleEpoch) return;
          }
        }
        await _styleTarget?.prepare();
        _styleStore?.onStyleLoaded();
        await _styleTarget?.flush();
        if (!mounted || epoch != _styleEpoch) return;
        _loadedStyle = style;
        // Renders what the collectors hold, content declared while the style
        // was loading included.
        _binder.bindOverlays(controller, infoBubbles: _bubbles);
        if (!mounted || epoch != _styleEpoch) return;
        controller.notifyStyleLoaded();
        if (!mounted || epoch != _styleEpoch) return;
        _cameraTick?.cancel();
        _cameraTick = null;
        await _readCamera(initial: true);
        if (!mounted || epoch != _styleEpoch || _announced) return;
        _announced = true;
        widget.state.setController(controller, moveToInitialCamera: false);
        _applyStyle();
        final padding = widget.state.uiSettings.paddings;
        if ([
          padding.left,
          padding.top,
          padding.right,
          padding.bottom,
        ].any((p) => p != 0)) {
          controller.applyUISettings(widget.state.uiSettings);
        }
        if (widget.content != null) await _compose(controller);
        if (!mounted) return;
        await widget.onMapReady?.call(controller);
      }),
    );
  }

  Future<void> _pending = Future.value();

  /// The live contributions of [MapLibreMapView.content] (cluster groups and
  /// other extensions), kept across rebuilds.
  MapContentHost? _contentHost;
  void _disposeContentHost() {
    final host = _contentHost;
    _contentHost = null;
    if (host != null) unawaited(host.dispose());
  }

  Future<void> _compose(MapLibreViewController controller) {
    return _pending = _pending.then(
      (_) => _run(() async {
        if (!mounted || controller != _controller) return;
        final host = _contentHost ??= MapContentHost(
          controller: controller,
          serviceRegistry: widget.state.serviceRegistry,
          recompose: () => _compose(controller),
        );
        await _binder.applyContent(
          () => widget.content?.call(_scope),
          host: host,
        );
        if (mounted) _updateAttributions();
      }),
    );
  }

  void _cameraMoved() {
    if (!_announced) return;
    _bubbles.updateAllLayouts();
    if (_cameraTick != null) return;
    _cameraTick = Timer(const Duration(milliseconds: 80), () {
      _cameraTick = null;
      unawaited(_run(() => _readCamera()));
    });
  }

  Future<void> _cameraIdle() {
    _cameraTick?.cancel();
    _cameraTick = null;
    return _readCamera(idle: true);
  }

  Future<void> _readCamera({bool idle = false, bool initial = false}) async {
    final camera = initial
        ? await _controller?.sendInitialCameraUpdate()
        : await _controller?.syncCamera(idle: idle);
    if (camera != null && mounted) {
      widget.state.updateCameraPosition(camera);
      _bubbles.updateCamera(camera);
      _updateAttributions();
      _saveState();
      widget.onCameraChanged?.call(camera);
    }
  }

  @override
  void didUpdateWidget(MapLibreMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    fw.WidgetsBinding.instance.addPostFrameCallback((_) => _applyStyle());
    final controller = _controller;
    if (_announced &&
        controller != null &&
        (widget.content != null || oldWidget.content != null)) {
      unawaited(_compose(controller));
    }
    if (!identical(oldWidget.state, widget.state)) {
      oldWidget.state.designChanged.removeListener(_designChanged);
      widget.state.designChanged.addListener(_designChanged);
      if (controller != null) {
        oldWidget.state.detachController(controller);
        // Extensions resolve services from the state's registry.
        _disposeContentHost();
        controller.markerRenderingRegistration?.dispose();
        controller.markerRenderingRegistration = registerMarkerRenderingSupport(
          controller,
          widget.state.serviceRegistry,
        );
      }
      if (_announced && controller != null)
        widget.state.setController(controller);
      _registerStyleService();
    }
  }

  @override
  void dispose() {
    widget.state.designChanged.removeListener(_designChanged);
    _styleRegistration?.dispose();
    _styleEffect.dispose();
    _saved.dispose();
    _cameraTick?.cancel();
    _disposeContentHost();
    final controller = _controller;
    if (controller != null) {
      _binder.destroy(controller, [widget.state]);
    } else {
      _binder.unbindOverlays();
    }
    unawaited(_scope.dispose());
    _bubbles.dispose();
    _attributions.dispose();
    final server = _server;
    if (server != null) unawaited(server.stop());
    super.dispose();
  }

  Future<Offset?> _project(GeoPointInterface point) async {
    final controller = _controller;
    if (controller == null) return null;
    return controller.holder.toScreenOffsetAsync(point);
  }

  double _nativeZoom(double zoom) =>
      ZoomAltitudeConverter.googleZoomToMaplibreZoom(zoom);

  @override
  fw.Widget build(fw.BuildContext context) => fw.LayoutBuilder(
    builder: (context, constraints) {
      _size = Size(constraints.maxWidth, constraints.maxHeight);
      _controller?.holder.size = _size;
      final settings = widget.state.uiSettings;
      final bounds = _restriction?.bounds;
      final nativeBounds = bounds?.toLatLngBounds();
      final minZoom = _restriction?.minZoom;
      final maxZoom = _restriction?.maxZoom;
      final nativeMap = ml.MapLibreMap(
        styleString: widget.state.mapDesignType.styleJsonURL,
        initialCameraPosition: mapLibreCameraPosition(
          widget.state.cameraPosition,
        ),
        scrollGesturesEnabled: settings.scrollGesture,
        zoomGesturesEnabled: settings.zoomGesture,
        rotateGesturesEnabled: settings.rotateGesture,
        tiltGesturesEnabled: settings.tiltGesture,
        cameraTargetBounds: nativeBounds == null
            ? ml.CameraTargetBounds.unbounded
            : ml.CameraTargetBounds(nativeBounds),
        minMaxZoomPreference: ml.MinMaxZoomPreference(
          minZoom == null ? null : _nativeZoom(minZoom),
          maxZoom == null ? null : _nativeZoom(maxZoom),
        ),
        trackCameraPosition: true,
        featureTapsTriggersMapClick: true,
        annotationOrder: const [],
        onMapCreated: (native) => _creating = _create(native),
        onStyleLoadedCallback: _onStyle,
        onCameraMoveStarted: (_) {
          final controller = _controller;
          final camera = controller?.map.cameraPosition;
          if (controller != null && camera != null) {
            controller.notifyCameraMoveStart(
              controller.cameraFromNative(camera),
            );
          }
        },
        onCameraMove: (_) => _cameraMoved(),
        onCameraIdle: () => unawaited(_run(_cameraIdle)),
        onMapClick: (pixel, point) {
          final controller = _controller;
          if (controller != null)
            unawaited(_run(() => controller.tap(pixel, point)));
        },
        onMapLongClick: (_, point) =>
            _controller?.emitMapLongClick(mapConductorPoint(point)),
      );
      return fw.Stack(
        fit: fw.StackFit.expand,
        children: [
          nativeMap,
          // Animations under the bubbles, as on android.
          MarkerAnimationLayer(
            store: _scope.markerAnimations,
            project: (point) => _controller!.holder.toScreenOffsetAsync(point),
          ),
          fw.ValueListenableBuilder(
            valueListenable: _attributions,
            builder: (context, attributions, _) =>
                MapAttributionOverlay(attributions: attributions),
          ),
          InfoBubbleLayer(host: _bubbles, project: _project),
        ],
      );
    },
  );
}

/// android-sdk の `createMapLibreViewController`。コントローラを組み立て、
/// [serviceRegistry] があれば [MarkerRenderingSupportKey] を登録する
/// （クラスタリングなどの拡張はここから描画先を作る）。
///
/// android-sdk takes a holder; maplibre_gl's controller is what a Flutter
/// map view has, so this takes it and the controller builds its holder. The
/// registration is disposed with the controller.
MapLibreViewController createMapLibreViewController(
  ml.MapLibreMapController map, {
  MarkerTilingOptions markerTiling = MarkerTilingOptions.Default,
  MutableMapServiceRegistry? serviceRegistry,
  MarkerIconInterface defaultMarkerIcon = const MapLibreDefaultMarkerIcon(),
  CircleTilingOptions circleTiling = CircleTilingOptions.Default,
  PolygonTilingOptions polygonTiling = PolygonTilingOptions.Default,
  PolylineTilingOptions polylineTiling = PolylineTilingOptions.Default,
  LocalTileServer? tileServer,
  double initialTilt = 0,
  void Function(MapUISettings)? onUISettings,
  void Function(CameraRestriction?)? onCameraRestriction,
  MapLibreDesignTypeChangeHandler? onDesignRequested,
}) {
  final mapController = MapLibreViewController(
    map: map,
    defaultMarkerIcon: defaultMarkerIcon,
    markerTiling: markerTiling,
    circleTiling: circleTiling,
    polygonTiling: polygonTiling,
    polylineTiling: polylineTiling,
    tileServer: tileServer,
    initialTilt: initialTilt,
    onUISettings: onUISettings,
    onCameraRestriction: onCameraRestriction,
    onDesignRequested: onDesignRequested,
  );
  if (serviceRegistry != null) {
    mapController.markerRenderingRegistration = registerMarkerRenderingSupport(
      mapController,
      serviceRegistry,
    );
  }
  return mapController;
}

/// Registers [mapController]'s [MarkerRenderingSupport] into [registry].
MapServiceRegistration registerMarkerRenderingSupport(
  MapLibreViewController mapController,
  MutableMapServiceRegistry registry,
) => registry.register(
  MarkerRenderingSupportKey,
  _MapLibreMarkerRenderingSupport(mapController),
);

class _MapLibreMarkerRenderingSupport
    extends MarkerRenderingSupport<MapLibreActualMarker> {
  _MapLibreMarkerRenderingSupport(this.mapController);

  final MapLibreViewController mapController;

  @override
  MarkerOverlayRendererInterface<MapLibreActualMarker> createMarkerRenderer(
    MarkerRenderingStrategyInterface<MapLibreActualMarker> strategy,
  ) => mapController.createMarkerRenderer(strategy);

  @override
  MarkerEventControllerInterface<MapLibreActualMarker>
  createMarkerEventController(
    StrategyMarkerController<MapLibreActualMarker> controller,
    MarkerOverlayRendererInterface<MapLibreActualMarker> renderer,
  ) => mapController.createMarkerEventController(controller, renderer);

  @override
  void registerMarkerEventController(
    MarkerEventControllerInterface<MapLibreActualMarker> controller,
  ) => mapController.registerMarkerEventController(controller);

  @override
  void unregisterMarkerEventController(
    MarkerEventControllerInterface<MapLibreActualMarker> controller,
  ) => unawaited(mapController.unregisterMarkerEventController(controller));

  @override
  void onMarkerRenderingReady() =>
      unawaited(mapController.sendInitialCameraUpdate());
}

MapLibreMarkerController getMarkerController(
  MapLibreMapViewHolderInterface holder,
  MarkerTilingOptions markerTiling, {
  MarkerIconInterface defaultMarkerIcon = const MapLibreDefaultMarkerIcon(),
  LocalTileServer? tileServer,
}) {
  final manager = MarkerManager<MapLibreActualMarker>.defaultManager();
  final markerLayer = MarkerLayer(
    sourceId: 'markers-source',
    layerId: 'markers-layer',
  );
  final dragLayer = MarkerDragLayer(
    sourceId: 'marker-drag-source',
    layerId: 'marker-drag-layer',
  );
  final renderer = MapLibreMarkerOverlayRenderer(
    holder: holder,
    markerLayer: markerLayer,
    dragLayer: dragLayer,
    markerManager: manager,
  );
  // The Dart tile server starts asynchronously, so the caller hands it in.
  final markerTileSet = tileServer == null
      ? null
      : MarkerTileSet(
          server: tileServer,
          defaultIcon: defaultMarkerIcon,
          options: markerTiling,
        );
  return MapLibreMarkerController(
    markerManager: manager,
    renderer: renderer,
    defaultIcon: defaultMarkerIcon,
    markerTileSet: markerTileSet,
  );
}

MapLibrePolylineController getPolylineController(
  MapLibreMapViewHolderInterface holder,
) {
  final polylineLayer = MapLibrePolylineLayer(
    sourceId: 'polyline-source',
    layerId: 'polyline-layer',
  );
  final polylineManager = PolylineManager<MapLibreActualPolyline>();
  final renderer = MapLibrePolylineOverlayRenderer(
    layer: polylineLayer,
    polylineManager: polylineManager,
    holder: holder,
  );
  return MapLibrePolylineController(renderer: renderer);
}

MapLibrePolygonController getPolygonController(
  MapLibreMapViewHolderInterface holder,
) {
  final polylineLayer = MapLibrePolylineLayer(
    sourceId: 'polygon-outline-source',
    layerId: 'polygon-outline-layer',
  );
  final polylineManager = PolylineManager<MapLibreActualPolyline>();
  final polylineOverlayRenderer = MapLibrePolylineOverlayRenderer(
    layer: polylineLayer,
    polylineManager: polylineManager,
    holder: holder,
  );
  final polygonManager = PolygonManager<MapLibreActualPolygon>();
  final polygonLayer = MapLibrePolygonLayer(
    sourceId: 'polygon-fill-source',
    layerId: 'polygon-fill-layer',
  );
  final polygonOverlayRenderer = MapLibrePolygonOverlayRenderer(
    layer: polygonLayer,
    polygonManager: polygonManager,
    holder: holder,
  );
  return MapLibrePolygonController(
    renderer: MapLibrePolygonCompositeRenderer(
      fill: polygonOverlayRenderer,
      outline: polylineOverlayRenderer,
    ),
  );
}

MapLibreCircleController getCircleController(
  MapLibreMapViewHolderInterface holder,
) {
  final circleLayer = MapLibreCircleLayer(
    sourceId: 'circle-source',
    layerId: 'circle-layer',
  );
  final circleManager = CircleManager<MapLibreActualCircle>();
  final renderer = MapLibreCircleOverlayRenderer(
    layer: circleLayer,
    circleManager: circleManager,
    holder: holder,
  );
  return MapLibreCircleController(
    renderer: renderer,
    circleManager: circleManager,
  );
}

MapLibreRasterLayerController getRasterLayerController(
  MapLibreMapViewHolderInterface holder,
) {
  final renderer = MapLibreRasterLayerOverlayRenderer(holder: holder);
  return MapLibreRasterLayerController(renderer: renderer);
}

MapLibreGroundImageController getGroundImageController(
  MapLibreMapViewHolderInterface holder,
) {
  final renderer = MapLibreGroundImageOverlayRenderer(holder: holder);
  return MapLibreGroundImageController(renderer: renderer);
}
