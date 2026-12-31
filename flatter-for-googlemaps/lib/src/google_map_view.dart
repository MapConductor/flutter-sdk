import 'dart:async';

import 'package:flatter_sdk_widgets/flatter_sdk_widgets.dart';
import 'package:flutter/widgets.dart' as fw;
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

import 'circle/google_map_circle_controller.dart';
import 'circle/google_map_circle_overlay_renderer.dart';
import 'google_map_design.dart';
import 'google_map_type_alias.dart';
import 'google_map_view_controller.dart';
import 'google_map_view_holder.dart';
import 'google_map_view_scope.dart';
import 'google_map_view_state_impl.dart';
import 'groundimage/google_map_ground_image_controller.dart';
import 'groundimage/google_map_ground_image_overlay_renderer.dart';
import 'marker/google_map_marker_renderer.dart';
import 'polygon/google_map_polygon_controller.dart';
import 'polygon/google_map_polygon_overlay_renderer.dart';
import 'polyline/google_map_polyline_controller.dart';
import 'polyline/google_map_polyline_overlay_renderer.dart';
import 'raster/google_map_raster_layer_controller.dart';
import 'raster/google_map_raster_layer_overlay_renderer.dart';

/// android-sdk の `GoogleMapView`。
///
/// The map is the plugin's platform view, driven through
/// [GoogleMapPlatformMap] (see there why google_maps_flutter's `GoogleMap`
/// widget is not used).
class GoogleMapView extends fw.StatefulWidget {
  const GoogleMapView({
    super.key,
    required this.state,
    this.restorationId,
    this.onMapReady,
    this.content,
    this.style,
    this.onDiagnostics,
    this.onCameraChanged,
    this.onError,
    this.defaultMarkerIcon,
    this.markerTiling = MarkerTilingOptions.Default,
    this.circleTiling = CircleTilingOptions.Default,
    this.polygonTiling = PolygonTilingOptions.Default,
    this.polylineTiling = PolylineTilingOptions.Default,
    this.enableLocalTiles = true,
  });

  final GoogleMapViewState state;
  final String? restorationId;

  /// How the map looks, when the app states it rather than naming a design.
  final MapViewStyle? style;
  final void Function(List<String>)? onDiagnostics;

  /// Owns the full overlay collection when provided.
  final void Function(GoogleMapViewScope)? content;
  final FutureOr<void> Function(GoogleMapViewController)? onMapReady;
  final void Function(MapCameraPosition)? onCameraChanged;
  final void Function(Object, StackTrace)? onError;

  /// The icon of markers without one; null is the core's [DefaultMarkerIcon].
  final MarkerIconInterface? defaultMarkerIcon;
  final MarkerTilingOptions markerTiling;
  final CircleTilingOptions circleTiling;
  final PolygonTilingOptions polygonTiling;
  final PolylineTilingOptions polylineTiling;
  final bool enableLocalTiles;

  @override
  fw.State<GoogleMapView> createState() => _GoogleMapViewState();
}

class _GoogleMapViewState extends fw.State<GoogleMapView>
    with fw.RestorationMixin {
  // Apart from google_maps_flutter's own counter, which starts at 0.
  static int _nextCreationId = 1 << 20;
  final int _creationId = _nextCreationId++;

  static const _saver = GoogleMapViewSaver();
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

  fw.Widget? _platformView;
  GoogleMapPlatformMap? _map;
  GoogleMapViewController? _controller;
  LocalTileServer? _server;
  Size? _size;
  double _devicePixelRatio = 1;
  bool _announced = false;
  bool _disposed = false;

  /// What [GoogleMapView.content] declares, collected per overlay kind and
  /// rendered through [_binder] once the map is loaded.
  final _scope = GoogleMapViewScope();
  late final _binder = MapViewBinder(_scope, onError: _report);

  /// The content's bubbles on screen, and the attributions to show (Google
  /// draws its own; these are the design's rules and the raster layers').
  final _bubbles = InfoBubbleLayerHost();
  final _attributions = MapAttributions();
  void _updateAttributions() => _attributions.update(
        design: widget.state.mapDesignType,
        rasterLayers: _scope.rasterLayerCollector.flow.value.values,
        camera: widget.state.cameraPosition,
      );
  final _styleEffect = MapViewStyleEffect();
  void _applyStyle() {
    if (mounted && _announced) {
      _styleEffect.apply(
        state: widget.state,
        controller: _controller,
        style: widget.style,
        onDiagnostics: widget.onDiagnostics,
      );
    }
  }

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
    _devicePixelRatio = density;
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
    _saveState();
    _updateAttributions();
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

  gm.MapConfiguration _initialConfiguration() {
    final settings = widget.state.uiSettings;
    return gm.MapConfiguration(
      compassEnabled: true,
      // MapConductor consumes marker taps, so the toolbar would never show.
      mapToolbarEnabled: false,
      mapTypeControlEnabled: false,
      fullscreenControlEnabled: false,
      streetViewControlEnabled: false,
      webCameraControlEnabled: true,
      cameraTargetBounds: gm.CameraTargetBounds.unbounded,
      mapType: googleMapType(widget.state.mapDesignType),
      minMaxZoomPreference: gm.MinMaxZoomPreference.unbounded,
      rotateGesturesEnabled: settings.rotateGesture,
      scrollGesturesEnabled: settings.scrollGesture,
      tiltGesturesEnabled: settings.tiltGesture,
      zoomGesturesEnabled: settings.zoomGesture,
      fortyFiveDegreeImageryEnabled: false,
      trackCameraPosition: true,
      // The Maps SDK for Android shows no zoom buttons unless asked.
      zoomControlsEnabled: false,
      liteModeEnabled: false,
      myLocationEnabled: false,
      myLocationButtonEnabled: false,
      padding: const fw.EdgeInsets.all(0),
      indoorViewEnabled: false,
      trafficEnabled: false,
      buildingsEnabled: true,
      markerType: gm.MarkerType.marker,
      mapId: '',
      style: '',
    );
  }

  Future<void> _onPlatformViewCreated(int id) async {
    await _run(() async {
      final platform = gm.GoogleMapsFlutterPlatform.instance;
      await platform.init(id);
      if (!mounted) {
        platform.dispose(mapId: id);
        return;
      }
      final map = _map = GoogleMapPlatformMap(
        id,
        initialCameraPosition: googleCameraPosition(
          widget.state.cameraPosition,
        ),
        configuration: _initialConfiguration(),
        devicePixelRatio: _devicePixelRatio,
      );
      if (widget.enableLocalTiles) {
        final server = await LocalTileServer.startServer();
        if (!mounted) {
          await server.stop();
          return;
        }
        _server = server;
      }
      final requested = widget.defaultMarkerIcon;
      final defaultIcon = requested == null
          ? await DefaultMarkerIcon().ready
          : requested is RasterizedMarkerIcon
          ? await requested.ready
          : requested;
      if (!mounted) return;
      final holder = GoogleMapViewHolder(map)..size = _size;
      final controller = _controller = createGoogleMapViewController(
        holder: holder,
        markerTiling: widget.markerTiling,
        serviceRegistry: widget.state.serviceRegistry,
        defaultMarkerIcon: defaultIcon,
        tileServer: _server,
        tilePixelRatio: tilePixelRatio(_devicePixelRatio),
        circleTiling: widget.circleTiling,
        polygonTiling: widget.polygonTiling,
        polylineTiling: widget.polylineTiling,
      );
      controller.onUISettings = (settings) {
        if (mounted) widget.state.uiSettings = settings;
      };
      controller.setCameraMoveListener(_cameraChanged);
      widget.state.connectController(controller, moveToInitialCamera: false);
      _announced = true;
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
      await _waitForSize();
      if (!mounted) return;
      // android-sdk waits for OnMapLoaded; the plugin has no such event, so
      // wait until the map reports a visible region (up to 3 s).
      for (var attempt = 0; attempt < 60; attempt++) {
        if (await map.hasVisibleRegion() || !mounted) break;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      if (!mounted) return;
      await controller.syncCamera(idle: true);
      if (!mounted) return;
      controller.onMapLoaded();
      _binder.bindOverlays(controller, infoBubbles: _bubbles);
      if (widget.content != null) await _compose(controller);
      if (!mounted) return;
      await widget.onMapReady?.call(controller);
    });
  }

  Future<Offset?> _project(GeoPointInterface point) async {
    final controller = _controller;
    if (controller == null) return null;
    return controller.holder.toScreenOffsetAsync(point);
  }

  /// android-sdk posts the first camera update until the view is laid out.
  Future<void> _waitForSize() async {
    for (var attempt = 0; attempt < 50; attempt++) {
      final size = _size;
      if (size != null && size.width > 0 && size.height > 0) return;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      if (!mounted) return;
    }
  }

  void _cameraChanged(MapCameraPosition camera) {
    if (!mounted) return;
    widget.state.updateCameraPosition(camera);
    _bubbles.updateCamera(camera);
    _bubbles.updateAllLayouts();
    _updateAttributions();
    _saveState();
    widget.onCameraChanged?.call(camera);
  }

  Future<void> _pending = Future.value();

  /// The live contributions of [GoogleMapView.content] (cluster groups and
  /// other extensions), kept across rebuilds.
  MapContentHost? _contentHost;
  void _disposeContentHost() {
    final host = _contentHost;
    _contentHost = null;
    if (host != null) unawaited(host.dispose());
  }

  Future<void> _compose(GoogleMapViewController controller) {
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

  @override
  void didUpdateWidget(GoogleMapView oldWidget) {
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
        if (_announced) {
          widget.state.connectController(controller);
        } else {
          controller.setMapDesignTypeChangeListener(
            widget.state.onMapDesignTypeChange,
          );
        }
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    widget.state.designChanged.removeListener(_designChanged);
    _styleEffect.dispose();
    _saved.dispose();
    _disposeContentHost();
    final controller = _controller;
    if (controller != null) {
      _binder.destroy(controller, [widget.state]);
    } else {
      _binder.unbindOverlays();
    }
    unawaited(_scope.dispose());
    _map?.dispose();
    _bubbles.dispose();
    _attributions.dispose();
    final server = _server;
    if (server != null) unawaited(server.stop());
    super.dispose();
  }

  @override
  fw.Widget build(fw.BuildContext context) => fw.LayoutBuilder(
    builder: (context, constraints) {
      _size = Size(constraints.maxWidth, constraints.maxHeight);
      _controller?.holder.size = _size;
      // The platform view is created once; later changes go through the
      // map (configuration, camera, objects), not through the widget.
      final nativeMap = _platformView ??= gm.GoogleMapsFlutterPlatform.instance
          .buildViewWithConfiguration(
            _creationId,
            (id) {
              if (!_disposed) unawaited(_onPlatformViewCreated(id));
            },
            widgetConfiguration: gm.MapWidgetConfiguration(
              initialCameraPosition: googleCameraPosition(
                widget.state.cameraPosition,
              ),
              textDirection:
                  fw.Directionality.maybeOf(context) ?? fw.TextDirection.ltr,
            ),
            mapConfiguration: _initialConfiguration(),
            mapObjects: const gm.MapObjects(),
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

/// android-sdk の `createGoogleMapViewController`。コントローラを組み立て、
/// [serviceRegistry] があれば [MarkerRenderingSupportKey] などを登録する
/// （クラスタリングなどの拡張はここから描画先を作る）。
///
/// The Dart tile server starts asynchronously, so the caller hands it in
/// ([tileServer]); without it markers and shapes are always native.
GoogleMapViewController createGoogleMapViewController({
  required GoogleMapViewHolder holder,
  MarkerTilingOptions markerTiling = MarkerTilingOptions.Default,
  MutableMapServiceRegistry? serviceRegistry,
  MarkerIconInterface? defaultMarkerIcon,
  LocalTileServer? tileServer,
  int tilePixelRatio = 1,
  CircleTilingOptions circleTiling = CircleTilingOptions.Default,
  PolygonTilingOptions polygonTiling = PolygonTilingOptions.Default,
  PolylineTilingOptions polylineTiling = PolylineTilingOptions.Default,
}) {
  final rasterLayerController = getRasterLayerController(
    holder,
    tileServer: tileServer,
    tilePixelRatio: tilePixelRatio,
  );
  final mapController = GoogleMapViewController(
    markerController: getMarkerController(
      holder,
      markerTiling,
      defaultMarkerIcon: defaultMarkerIcon ?? DefaultMarkerIcon(),
      tileServer: tileServer,
    ),
    groundImageController: getGroundImageController(holder),
    polylineController: getPolylineController(holder),
    polygonController: getPolygonController(holder),
    circleController: getCircleController(holder),
    rasterLayerController: rasterLayerController,
    holder: holder,
  );
  if (tileServer != null) {
    mapController.setTileServer(
      tileServer,
      circleTiling: circleTiling,
      polygonTiling: polygonTiling,
      polylineTiling: polylineTiling,
    );
  }

  if (serviceRegistry != null) {
    // Google displays each overlay tile across 256 dp regardless of its
    // encoded pixel dimensions. Rasterisers must size style paint for that slot.
    serviceRegistry.put(RasterTilePreferenceKey, _GoogleRasterTilePreference());
    // オーバーレイをタップに対して透過させられるか（android-sdk 実測 2026-08-09）。
    // Polygon / Polyline / Circle / GroundOverlay は透過し、地図のタップが発火するので
    // コアのカスケードへ寄せてある。ただし Marker には clickable 相当の API が無く、
    // タップは常に消費される。
    serviceRegistry.declare(
      MapCapability.ClickPassthrough,
      const MapCapabilityStatus.Degraded(
        'overlays pass taps through, but Marker has no clickable flag so marker taps '
        'are always consumed by the SDK',
      ),
    );
    mapController.markerRenderingRegistration = registerMarkerRenderingSupport(
      mapController,
      serviceRegistry,
    );
  }
  return mapController;
}

class _GoogleRasterTilePreference extends RasterTilePreference {
  @override
  int get preferredTileSize => 256;
}

/// Registers [mapController]'s [MarkerRenderingSupport] into [registry].
MapServiceRegistration registerMarkerRenderingSupport(
  GoogleMapViewController mapController,
  MutableMapServiceRegistry registry,
) => registry.register(
  MarkerRenderingSupportKey,
  _GoogleMapMarkerRenderingSupport(mapController),
);

class _GoogleMapMarkerRenderingSupport
    extends MarkerRenderingSupport<GoogleMapActualMarker> {
  _GoogleMapMarkerRenderingSupport(this.mapController);

  final GoogleMapViewController mapController;

  @override
  MarkerOverlayRendererInterface<GoogleMapActualMarker> createMarkerRenderer(
    MarkerRenderingStrategyInterface<GoogleMapActualMarker> strategy,
  ) => GoogleMapMarkerRenderer(
    holder: mapController.holder,
    markerManager: strategy.markerManager,
  );

  @override
  MarkerEventControllerInterface<GoogleMapActualMarker>
  createMarkerEventController(
    StrategyMarkerController<GoogleMapActualMarker> controller,
    MarkerOverlayRendererInterface<GoogleMapActualMarker> renderer,
  ) => mapController.createMarkerEventController(controller);

  @override
  void registerMarkerEventController(
    MarkerEventControllerInterface<GoogleMapActualMarker> controller,
  ) => mapController.registerMarkerEventController(controller);

  @override
  void unregisterMarkerEventController(
    MarkerEventControllerInterface<GoogleMapActualMarker> controller,
  ) => mapController.unregisterMarkerEventController(controller);

  @override
  void onMarkerRenderingReady() => mapController.onMarkerRenderingReady();
}

GoogleMapPolygonController getPolygonController(GoogleMapViewHolder holder) {
  final renderer = GoogleMapPolygonOverlayRenderer(holder: holder);
  return GoogleMapPolygonController(renderer: renderer);
}

GoogleMapGroundImageController getGroundImageController(
  GoogleMapViewHolder holder,
) {
  final renderer = GoogleMapGroundImageOverlayRenderer(holder: holder);
  return GoogleMapGroundImageController(renderer: renderer);
}

GoogleMapCircleController getCircleController(GoogleMapViewHolder holder) {
  final renderer = GoogleMapCircleOverlayRenderer(holder: holder);
  return GoogleMapCircleController(renderer: renderer);
}

GoogleMapPolylineController getPolylineController(GoogleMapViewHolder holder) {
  final renderer = GoogleMapPolylineOverlayRenderer(holder: holder);
  return GoogleMapPolylineController(renderer: renderer);
}

GoogleMapMarkerController getMarkerController(
  GoogleMapViewHolder holder,
  MarkerTilingOptions markerTiling, {
  required MarkerIconInterface defaultMarkerIcon,
  LocalTileServer? tileServer,
}) {
  final markerManager = MarkerManager<GoogleMapActualMarker>.defaultManager();
  final renderer = GoogleMapMarkerRenderer(
    holder: holder,
    markerManager: markerManager,
  );
  // The Dart tile server starts asynchronously, so the caller hands it in.
  final markerTileSet = tileServer == null
      ? null
      : MarkerTileSet(
          server: tileServer,
          defaultIcon: defaultMarkerIcon,
          options: markerTiling,
        );
  return GoogleMapMarkerController.create(
    renderer: renderer,
    markerManager: markerManager,
    defaultIcon: defaultMarkerIcon,
    markerTileSet: markerTileSet,
  );
}

GoogleMapRasterLayerController getRasterLayerController(
  GoogleMapViewHolder holder, {
  LocalTileServer? tileServer,
  int tilePixelRatio = 1,
}) {
  final renderer = GoogleMapRasterLayerOverlayRenderer(
    holder: holder,
    tileServer: tileServer,
    tilePixelRatio: tilePixelRatio,
  );
  return GoogleMapRasterLayerController(renderer: renderer);
}
