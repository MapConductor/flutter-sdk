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
import 'raster/maplibre_raster_layer_controller.dart';
import 'maplibre_shape_overlay_renderer.dart';

export 'marker/maplibre_marker_controller.dart';

export 'maplibre_view_controller_interface.dart';
part 'map_camera_position.dart';
part 'maplibre_view_controller_style.dart';
part 'maplibre_view_controller_camera.dart';
part 'maplibre_view_controller_gestures.dart';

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
  late final MapLibreRasterLayerOverlayRenderer _rasters;
  late final MapLibrePolygonController _polygonController;
  final Set<int> _polygonZLayers = {};
  final _styleLock = Mutex();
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
    // Source and layer ids as android-sdk's MapLibreMapView get*Controller.
    _markerRenderer = MapLibreMarkerOverlayRenderer(
      holder: holder,
      markerManager: MarkerManager<MapLibreActualMarker>.defaultManager(),
      markerLayer: MarkerLayer(
        sourceId: 'markers-source',
        layerId: 'markers-layer',
      ),
      dragLayer: MarkerDragLayer(
        sourceId: 'marker-drag-source',
        layerId: 'marker-drag-layer',
      ),
    );
    _lines = MapLibrePolylineOverlayRenderer(
      layer: MapLibrePolylineLayer(
        sourceId: 'polyline-source',
        layerId: 'polyline-layer',
      ),
      polylineManager: PolylineManager<MapLibreActualPolyline>(),
      holder: holder,
    );
    _polygons = MapLibrePolygonCompositeRenderer(
      fill: MapLibrePolygonOverlayRenderer(
        layer: MapLibrePolygonLayer(
          sourceId: 'polygon-fill-source',
          layerId: 'polygon-fill-layer',
        ),
        polygonManager: PolygonManager<MapLibreActualPolygon>(),
        holder: holder,
      ),
      outline: MapLibrePolylineOverlayRenderer(
        layer: MapLibrePolylineLayer(
          sourceId: 'polygon-outline-source',
          layerId: 'polygon-outline-layer',
        ),
        polylineManager: PolylineManager<MapLibreActualPolyline>(),
        holder: holder,
      ),
    );
    _circles = MapLibreCircleOverlayRenderer(
      layer: MapLibreCircleLayer(
        sourceId: 'circle-source',
        layerId: 'circle-layer',
      ),
      circleManager: CircleManager<MapLibreActualCircle>(),
      holder: holder,
    );
    _ground = MapLibreGroundImageOverlayRenderer(map);
    _rasters = MapLibreRasterLayerOverlayRenderer(holder);
    final circles = MapLibreCircleController(renderer: _circles);
    final polygons = _polygonController = MapLibrePolygonController(
      renderer: _polygons,
    );
    final lines = MapLibrePolylineController(renderer: _lines);
    final ground = MapLibreGroundImageController(renderer: _ground);
    final rasters = MapLibreRasterLayerController(renderer: _rasters);
    final markerTiles = tileServer == null
        ? null
        : MarkerTileSet(
            server: tileServer,
            defaultIcon: defaultMarkerIcon,
            options: markerTiling,
            onRasterLayerUpdate: (layer) async {
              if (_disposed) return;
              if (layer == null) {
                await unmountRasterLayer('marker-tiles');
              } else {
                await mountRasterLayer(layer);
              }
            },
          );
    markers = MapLibreMarkerController(
      markerManager: _markerRenderer.markerManager,
      renderer: _markerRenderer,
      defaultIcon: defaultMarkerIcon,
      markerTileSet: markerTiles,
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
    map.onFeatureDrag.add(_onFeatureDrag);
  }

  @override
  void destroy() {
    if (_disposed) return;
    _disposed = true;
    _markerRenderer.dispose();
    map.onFeatureDrag.remove(_onFeatureDrag);
    _designListener = null;
    super.destroy();
  }
}
