import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

import '../maplibre_overlay_stacking.dart';
import '../maplibre_map_view_holder.dart';
import '../web/maplibre_web_protocols_stub.dart'
    if (dart.library.js_interop) '../web/maplibre_web_protocols.dart';

typedef MapLibreRasterLayerHandle = ({String sourceId, String layerId});

class MapLibreRasterLayerOverlayRenderer
    extends RasterLayerOverlayRendererInterface<MapLibreRasterLayerHandle> {
  MapLibreRasterLayerOverlayRenderer({required this.holder});
  final MapLibreMapViewHolderInterface holder;
  ml.MapLibreMapController get map => holder.map;
  final _layers = <String, RasterLayerState>{};
  final _mounted = <String>{};
  final _dirty = <String>{};

  MapLibreRasterLayerHandle _handle(String id) =>
      (sourceId: 'raster-source-$id', layerId: 'raster-layer-$id');

  void resetStyle() {
    _mounted.clear();
    _dirty.addAll(_layers.keys);
  }

  @override
  List<MapLibreRasterLayerHandle?> onAdd(
    List<OverlayAddParams<RasterLayerState>> data,
  ) => [for (final item in data) _store(item.state)];

  @override
  List<MapLibreRasterLayerHandle?> onChange(
    List<
      OverlayRendererInterfaceChangeParamsInterface<RasterLayerEntityInterface<MapLibreRasterLayerHandle>>
    >
    data,
  ) => [for (final item in data) _store(item.current.state)];

  MapLibreRasterLayerHandle _store(RasterLayerState state) {
    _layers[state.id] = state.copy();
    _dirty.add(state.id);
    return _handle(state.id);
  }

  @override
  void onRemove(
    List<RasterLayerEntityInterface<MapLibreRasterLayerHandle>> data,
  ) {
    for (final entity in data) {
      _layers.remove(entity.state.id);
      _dirty.add(entity.state.id);
    }
  }

  @override
  Future<void> onPostProcess() async {
    if (_dirty.isEmpty) return;
    final ids = _dirty.toList()
      ..sort(
        (a, b) => (_layers[a]?.zIndex ?? 0).compareTo(_layers[b]?.zIndex ?? 0),
      );
    for (final id in ids) {
      final handle = _handle(id);
      if (_mounted.contains(id)) {
        await MapLibreOverlayStacking.remove(map, handle.layerId);
        await map.removeSource(handle.sourceId);
        _mounted.remove(id);
      }
      final state = _layers[id];
      if (state != null) {
        final source = switch (state.source) {
          final UrlTemplate url => ml.RasterSourceProperties(
            tiles: [mapLibreWebRasterUrl(url.template)],
            tileSize: url.tileSize.toDouble(),
            minzoom: url.minZoom?.toDouble(),
            maxzoom: url.maxZoom?.toDouble(),
            scheme: url.scheme == TileScheme.TMS ? 'tms' : 'xyz',
          ),
          final TileJson tile => ml.RasterSourceProperties(
            url: mapLibreWebRasterUrl(tile.url),
          ),
          final ArcGisService service => ml.RasterSourceProperties(
            tiles: [
              mapLibreWebRasterUrl(
                '${service.serviceUrl.replaceFirst(RegExp(r'/+$'), '')}/tile/{z}/{y}/{x}',
              ),
            ],
            tileSize: 256,
          ),
        };
        await map.addSource(handle.sourceId, source);
        await _addToStack(handle, state);
        _mounted.add(id);
      }
      _dirty.remove(id);
    }
  }
}

extension on MapLibreRasterLayerOverlayRenderer {
  /// 帯の順（[MapLibreOverlayStacking]）で足す。アプリのラスターはラスターの帯
  /// （一番下、ベースマップのラベルの下）、各タイルはそれぞれの帯の一番下。
  Future<void> _addToStack(
    MapLibreRasterLayerHandle handle,
    RasterLayerState state,
  ) {
    final key = switch (state.id) {
      'marker-tiles' => MapLibreOverlayStacking.MARKER_TILE,
      POLYGON_TILE_LAYER_ID => MapLibreOverlayStacking.POLYGON_TILE,
      CIRCLE_TILE_LAYER_ID => MapLibreOverlayStacking.CIRCLE_TILE,
      POLYLINE_TILE_LAYER_ID => MapLibreOverlayStacking.POLYLINE_TILE,
      _ => MapLibreOverlayStacking.key(OverlayKind.RasterLayer, state.zIndex),
    };
    return MapLibreOverlayStacking.add(
      map,
      MapLibreLayer(
        id: handle.layerId,
        sourceId: handle.sourceId,
        properties: ml.RasterLayerProperties(
          rasterOpacity: state.opacity.clamp(0.0, 1.0),
          rasterFadeDuration: 0,
          visibility: state.visible ? 'visible' : 'none',
        ),
      ),
      key,
    );
  }
}

typedef MapLibreRasterOverlayRenderer = MapLibreRasterLayerOverlayRenderer;
