import 'dart:async';
import 'dart:developer' as developer;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

import '../google_map_type_alias.dart';
import '../google_map_view_holder.dart';
import '../google_map_z_index.dart';
import 'google_local_tile_request_queue.dart';
import 'google_tile_fetch.dart';

/// android-sdk の `GoogleMapRasterLayerOverlayRenderer`。
///
/// Every raster layer is a plugin tile overlay whose tiles Dart provides:
/// remote tiles are fetched with the layer's headers (android-sdk's OkHttp
/// call), tiles of the map's own [LocalTileServer] render in-process through
/// a [GoogleLocalTileRequestQueue] (android-sdk's `renderLocalTile`).
class GoogleMapRasterLayerOverlayRenderer
    extends RasterLayerOverlayRendererInterface<GoogleMapActualRasterLayer> {
  GoogleMapRasterLayerOverlayRenderer({
    required this.holder,
    GoogleTileFetch? fetch,
    this.tileServer,
    this.tilePixelRatio = 1,
  }) : _fetch = fetch ?? fetchGoogleTile;

  final GoogleMapViewHolder holder;
  final GoogleTileFetch _fetch;

  /// The map's tile server (marker and shape tiles), rendered in-process.
  LocalTileServer? tileServer;

  /// Pixels per logical pixel of the local tiles: Google shows every tile
  /// across 256 dp whatever its pixel size, so local tiles render at the
  /// device's ratio to stay sharp.
  int tilePixelRatio;

  static var _nextOverlayId = 0;
  final _stopwatch = Stopwatch()..start();

  final _localRequests = <gm.TileOverlayId, GoogleLocalTileRequestQueue>{};

  /// 各オーバーレイがタイルを最後に返した時刻。差し替えた古い方を外す時機に使う。
  final _tileActivity = <gm.TileOverlayId, _Activity>{};

  /// 差し替え済みで、新しい方のタイルが揃うのを待って外す古いオーバーレイ。
  final _retiring = <gm.TileOverlayId>{};

  /// 各オーバーレイに渡したタイルプロバイダ。外すときに中身を切り離す。
  final _providers = <gm.TileOverlayId, _DetachableTileProvider>{};

  void updateLocalZoom(double zoom) {
    for (final requests in _localRequests.values) {
      requests.updateZoom(zoom);
    }
  }

  /// Google backs off retryable empty tiles (the plugin answers a failed
  /// tile with NO_TILE, which Google keeps). Clear that after a zoom
  /// settles, so returning to a cancelled zoom does not keep holes.
  void refreshLocalTilesAfterZoom() {
    _localRequests.forEach((overlay, requests) {
      if (requests.consumeRetryAfterZoom()) {
        unawaited(holder.map.clearTileCache(overlay));
      }
    });
  }

  void cancelLocalRequests() {
    for (final requests in _localRequests.values) {
      requests.close();
    }
    _localRequests.clear();
  }

  /// Takes every overlay this renderer added off the map.
  void removeAllLayers() {
    cancelLocalRequests();
    for (final overlay in {..._tileActivity.keys, ..._retiring}) {
      unawaited(holder.map.removeTileOverlay(overlay));
    }
    _tileActivity.clear();
    _retiring.clear();
    for (final provider in _providers.values) {
      provider.detach();
    }
    _providers.clear();
  }

  void _forget(gm.TileOverlayId overlay) {
    _tileActivity.remove(overlay);
    _providers.remove(overlay)?.detach();
  }

  static bool _isMarkerTileRaster(RasterLayerState state) =>
      state.id.startsWith(_MARKER_TILE_RASTER_ID_PREFIX);

  // Google は TileOverlay・GroundOverlay・Polygon・Circle・Polyline を 1 本の zIndex で重ねる
  // （Marker は常にその上）。帯の順（OverlayStacking）に沿って値を割り当てる。
  static int resolveOverlayZIndex(RasterLayerState state) {
    if (_isMarkerTileRaster(state)) {
      // マーカーのタイルはマーカーの帯（ポリラインより上）。
      return googleZIndex(OverlayKind.Marker, INT_MIN_VALUE);
    } else if (state.id == POLYGON_TILE_LAYER_ID) {
      // ポリゴンのタイルはポリゴンの帯の一番下（GroundImage より上、ネイティブのポリゴンより下）。
      return googleZIndex(OverlayKind.Polygon, INT_MIN_VALUE);
    } else if (state.id == CIRCLE_TILE_LAYER_ID) {
      return googleZIndex(OverlayKind.Circle, INT_MIN_VALUE);
    } else if (state.id == POLYLINE_TILE_LAYER_ID) {
      // ポリラインのタイルはポリラインの帯の一番下（サークルより上、ネイティブのポリラインより下）。
      return googleZIndex(OverlayKind.Polyline, INT_MIN_VALUE);
    }
    return googleZIndex(OverlayKind.RasterLayer, state.zIndex);
  }

  @override
  Future<List<GoogleMapActualRasterLayer?>> onAdd(
    List<RasterLayerOverlayRendererInterfaceAddParamsInterface> data,
  ) async => [for (final params in data) await _addLayer(params.state)];

  @override
  Future<List<GoogleMapActualRasterLayer?>> onChange(
    List<
      RasterLayerOverlayRendererInterfaceChangeParamsInterface<
        GoogleMapActualRasterLayer
      >
    >
    data,
  ) async {
    final result = <GoogleMapActualRasterLayer?>[];
    for (final params in data) {
      final prev = params.prev;
      final next = params.current.state;
      if (prev.state.source != next.source || prev.state.debug != next.debug) {
        // 先に外すと、新しいタイルが届くまでの間（マーカータイルで 0.3 秒ほど）
        // レイヤーが丸ごと消えて点滅する。新しい方を足してから古い方を外す。
        _localRequests.remove(prev.layer.tileOverlayId)?.close();
        final added = await _addLayer(next);
        _retireWhenReplaced(prev.layer.tileOverlayId, added?.tileOverlayId);
        result.add(added);
      } else {
        result.add(await _updateLayer(prev.layer, next));
      }
    }
    return result;
  }

  @override
  Future<void> onRemove(
    List<RasterLayerEntityInterface<GoogleMapActualRasterLayer>> data,
  ) async {
    for (final entity in data) {
      final id = entity.layer.tileOverlayId;
      _localRequests.remove(id)?.close();
      _forget(id);
      await holder.map.removeTileOverlay(id);
    }
    for (final id in _retiring) {
      _forget(id);
      await holder.map.removeTileOverlay(id);
    }
    _retiring.clear();
  }

  @override
  void onCameraChanged(MapCameraPosition mapCameraPosition) =>
      updateLocalZoom(mapCameraPosition.zoom);

  /// [old] を、[replacement] がタイルを返し終えたころに外す。
  ///
  /// Google Maps にはタイルを描き終えた通知が無いので、新しい方がタイルを 1 枚以上返し、
  /// そのあと [_RETIRE_QUIET_MS] のあいだ頼まれなくなったら揃ったとみなす。地図が
  /// 何も頼まない（見えている範囲にタイルが無い）こともあるので、[_RETIRE_TIMEOUT_MS] で
  /// 打ち切って外す。
  void _retireWhenReplaced(
    gm.TileOverlayId old,
    gm.TileOverlayId? replacement,
  ) {
    _retiring.add(old);
    final activity = replacement == null ? null : _tileActivity[replacement];
    final start = _stopwatch.elapsedMilliseconds;
    unawaited(() async {
      while (true) {
        final now = _stopwatch.elapsedMilliseconds;
        if (now - start >= _RETIRE_TIMEOUT_MS) break;
        final last = activity?.last ?? 0;
        if (last > 0 && now - last >= _RETIRE_QUIET_MS) break;
        await Future<void>.delayed(
          const Duration(milliseconds: _RETIRE_POLL_MS),
        );
      }
      if (_retiring.remove(old)) {
        _forget(old);
        await holder.map.removeTileOverlay(old);
      }
    }());
  }

  @override
  Future<void> onPostProcess() async {}

  Future<GoogleMapActualRasterLayer?> _addLayer(RasterLayerState state) async {
    final tileSpec = _resolveTileSpec(state);
    if (tileSpec == null) {
      developer.log(
        'addLayer: resolveTileSpec returned null for id=${state.id}',
        name: _TAG,
      );
      return null;
    }
    final headers = <String, String>{...?state.extraHeaders};
    final userAgent = state.userAgent.trim();
    headers['User-Agent'] = userAgent.isNotEmpty
        ? userAgent
        : RasterLayerState.DEFAULT_USER_AGENT;
    if (!googleTileFetchSetsUserAgent) {
      RasterHeaderRuleSet.warnUserAgentUnsupportedOnWeb('Google Maps', state);
    }

    // Only the map's own local routes bypass the transport. Remote raster
    // sources retain their headers and user agent.
    final server = tileServer;
    final local =
        server != null &&
        tileSpec.template.startsWith('${server.baseUrl}/tiles/');
    final requests = local
        ? (GoogleLocalTileRequestQueue(
            (url, cancelled) =>
                server.renderLocalTile(url, isCancelled: cancelled),
          )..updateZoom(holder.map.cameraPosition.zoom))
        : null;
    final activity = _Activity();
    final ratio = local ? tilePixelRatio : 1;
    final pixelSuffix = tilePixelRatioSuffix(ratio);

    Future<gm.Tile> getTile(int x, int y, int? zoom) async {
      final z = zoom ?? 0;
      if ((tileSpec.minZoom != null && z < tileSpec.minZoom!) ||
          (tileSpec.maxZoom != null && z > tileSpec.maxZoom!)) {
        return gm.TileProvider.noTile;
      }
      final schemeY = tileSpec.scheme == TileScheme.TMS ? (1 << z) - 1 - y : y;
      final url = tileSpec.template
          .replaceAll('{x}', '$x')
          .replaceAll('{y}', local ? '$schemeY$pixelSuffix' : '$schemeY')
          .replaceAll('{z}', '$z');

      // A cancelled/failed local tile is retryable: the queue marks it and
      // [refreshLocalTilesAfterZoom] clears the overlay's cache.
      final bytes = requests != null
          ? await requests.renderTile(url, z)
          : await _fetch(url, headers);
      if (bytes == null) return gm.TileProvider.noTile;
      activity.last = _stopwatch.elapsedMilliseconds;
      final rendered = state.debug
          ? await _addDebugOverlay(
              bytes,
              tileSpec.tileSize * ratio,
              x,
              schemeY,
              z,
              tileSpec.scheme,
            )
          : bytes;
      return gm.Tile(tileSpec.tileSize, tileSpec.tileSize, rendered);
    }

    final id = gm.TileOverlayId('${state.id}#${++_nextOverlayId}');
    final provider = _DetachableTileProvider(getTile);
    final overlay = gm.TileOverlay(
      tileOverlayId: id,
      tileProvider: provider,
      zIndex: resolveOverlayZIndex(state),
      transparency: _opacityToTransparency(state.opacity),
      visible: state.visible,
      // The plugin's tile size is the logical size every tile covers; Google
      // draws overlay tiles across 256 dp.
      tileSize: 256,
    );
    _tileActivity[id] = activity;
    _providers[id] = provider;
    if (requests != null) _localRequests[id] = requests;
    await holder.map.addTileOverlay(overlay);
    return overlay;
  }

  Future<GoogleMapActualRasterLayer> _updateLayer(
    GoogleMapActualRasterLayer overlay,
    RasterLayerState state,
  ) async {
    final next = overlay.copyWith(
      visibleParam: state.visible,
      transparencyParam: _opacityToTransparency(state.opacity),
      zIndexParam: resolveOverlayZIndex(state),
    );
    await holder.map.addTileOverlay(next);
    return next;
  }

  static _TileSpec? _resolveTileSpec(
    RasterLayerState state,
  ) => switch (state.source) {
    final UrlTemplate source => _TileSpec(
      template: source.template,
      tileSize: source.tileSize,
      scheme: source.scheme,
      minZoom: source.minZoom,
      maxZoom: source.maxZoom,
    ),
    final ArcGisService source => _TileSpec(
      template:
          '${source.serviceUrl.replaceFirst(RegExp(r'/+$'), '')}/tile/{z}/{y}/{x}',
      tileSize: RasterLayerSource.DEFAULT_TILE_SIZE,
      scheme: TileScheme.XYZ,
    ),
    TileJson() => () {
      developer.log(
        'Google Maps does not support TileJson raster sources.',
        name: 'MapConductor',
      );
      return null;
    }(),
  };

  static double _opacityToTransparency(double opacity) =>
      (1.0 - opacity.clamp(0.0, 1.0)).clamp(0.0, 1.0);

  static const _TAG = 'GoogleMapRasterLayerOverlayRenderer';

  /// 新しいオーバーレイへの依頼がこれだけ途切れたら、古い方を外す。
  static const _RETIRE_QUIET_MS = 150;

  /// 新しい方が何も頼まれなくても、古い方はこれだけ待って外す。
  static const _RETIRE_TIMEOUT_MS = 1500;
  static const _RETIRE_POLL_MS = 30;
  static const _MARKER_TILE_RASTER_ID_PREFIX = 'marker-tile';

  static Future<Uint8List> _addDebugOverlay(
    Uint8List input,
    int tileSize,
    int x,
    int y,
    int zoom,
    TileScheme scheme,
  ) async {
    try {
      final codec = await ui.instantiateImageCodec(input);
      final frame = await codec.getNextFrame();
      final image = frame.image;
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawImage(image, ui.Offset.zero, ui.Paint());
      final side = (tileSize - 1).toDouble();
      final stroke = ui.Paint()
        ..style = ui.PaintingStyle.stroke
        ..color = const ui.Color(0xffff00ff)
        ..strokeWidth = 2;
      // Draw top and left edges prominently, plus full border.
      canvas.drawRect(ui.Rect.fromLTWH(0, 0, side, side), stroke);
      final builder =
          ui.ParagraphBuilder(
              ui.ParagraphStyle(fontFamily: 'monospace', fontSize: 22),
            )
            ..pushStyle(ui.TextStyle(color: const ui.Color(0xffff00ff)))
            ..addText(
              'z=$zoom x=$x y=$y ${scheme.name}\n'
              'size=$tileSize bytes=${input.length}',
            );
      final paragraph = builder.build()
        ..layout(ui.ParagraphConstraints(width: tileSize.toDouble()));
      canvas.drawRect(
        ui.Rect.fromLTWH(
          0,
          0,
          paragraph.maxIntrinsicWidth + 12,
          paragraph.height + 12,
        ),
        ui.Paint()..color = const ui.Color(0x8c000000),
      );
      canvas.drawParagraph(paragraph, const ui.Offset(6, 6));
      final out = await recorder.endRecording().toImage(
        image.width,
        image.height,
      );
      final png = await out.toByteData(format: ui.ImageByteFormat.png);
      return png == null ? input : png.buffer.asUint8List();
    } catch (_) {
      return input;
    }
  }
}

class _Activity {
  int last = 0;
}

/// SDK に渡すのはこれ。[detach] したあとは何も返さず、元のプロバイダも掴まない。
class _DetachableTileProvider implements gm.TileProvider {
  _DetachableTileProvider(this._delegate);

  Future<gm.Tile> Function(int x, int y, int? zoom)? _delegate;

  @override
  Future<gm.Tile> getTile(int x, int y, int? zoom) =>
      _delegate?.call(x, y, zoom) ?? Future.value(gm.TileProvider.noTile);

  void detach() => _delegate = null;
}

class _TileSpec {
  const _TileSpec({
    required this.template,
    required this.tileSize,
    required this.scheme,
    this.minZoom,
    this.maxZoom,
  });

  final String template;
  final int tileSize;
  final TileScheme scheme;
  final int? minZoom;
  final int? maxZoom;
}
