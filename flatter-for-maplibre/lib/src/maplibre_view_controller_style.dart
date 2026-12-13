part of 'maplibre_view_controller.dart';

mixin _MapLibreViewControllerStyle on _MapLibreControllerBase {
  MapLibreDesignTypeChangeHandler? _designListener;

  Future<void> _mountTiles(String id, String? url, int size) async {
    if (_disposed) return;
    if (url == null) {
      await unmountRasterLayer(id);
    } else {
      await mountRasterLayer(
        RasterLayerState(
          id: id,
          source: RasterLayerSource.UrlTemplate(template: url, tileSize: size),
        ),
      );
    }
  }

  @override
  Future<void> compositionPolygons(List<PolygonState> data) async {
    await super.compositionPolygons(data);
    await _styleLock.withLock(() async {
      if (holder.styleLoaded && !_disposed) await ensurePolygonZLayers();
    });
  }

  @override
  Future<void> updatePolygon(PolygonState state) async {
    await super.updatePolygon(state);
    await _styleLock.withLock(() async {
      if (holder.styleLoaded && !_disposed) await ensurePolygonZLayers();
    });
  }

  Future<void> ensureGeoJsonSource(String sourceId) async {
    try {
      await map.addGeoJsonSource(sourceId, mapLibreFeatures(const []));
    } catch (_) {
      // Already on this style.
    }
  }

  /// android-sdk の `setupStyle`。新しいスタイルにソースと層を載せ直し、描き直す。
  /// 層の位置は [MapLibreOverlayStacking] が帯の順で決める（追加の順に依らない）。
  Future<void> restoreStyle({bool notify = true}) =>
      _styleLock.withLock(() async {
        if (_disposed) return;
        holder.styleLoaded = false;
        _markerRenderer.resetStyle();
        _ground.resetStyle();
        _rasters.resetStyle();

        await _markerRenderer.ensureStyleImages();

        // Polygon sources only (layers will be added per zIndex)
        await ensureGeoJsonSource(_polygons.outline.layer.sourceId);
        await ensureGeoJsonSource(_polygons.fill.layer.sourceId);

        await ensureGeoJsonSource(_circles.layer.sourceId);
        await MapLibreOverlayStacking.add(
          map,
          _circles.layer.layer,
          MapLibreOverlayStacking.key(OverlayKind.Circle),
        );
        // 線は塗りの直後（同じ鍵なら後から入れたものが上）。
        await MapLibreOverlayStacking.add(
          map,
          _circles.layer.strokeLayer,
          MapLibreOverlayStacking.key(OverlayKind.Circle),
        );

        await ensureGeoJsonSource(_lines.layer.sourceId);
        await MapLibreOverlayStacking.add(
          map,
          _lines.layer.layer,
          MapLibreOverlayStacking.key(OverlayKind.Polyline),
        );

        // The new style has none of the previous style's z layers.
        _polygonZLayers.clear();
        await ensurePolygonZLayers();

        await ensureGeoJsonSource(_markerRenderer.markerLayer.sourceId);
        await MapLibreOverlayStacking.add(
          map,
          _markerRenderer.markerLayer.layer,
          MapLibreOverlayStacking.key(OverlayKind.Marker),
        );
        await ensureGeoJsonSource(_markerRenderer.dragLayer.sourceId);
        await MapLibreOverlayStacking.add(
          map,
          _markerRenderer.dragLayer.layer,
          MapLibreOverlayStacking.MARKER_DRAG,
        );

        holder.styleLoaded = true;

        // android-sdk の setupStyle と同じく、グループ（クラスタリングなど）の
        // 層を本体のマーカーの後に同じ帯の鍵で載せ直す。
        for (final renderer in _markerGroupRenderers) {
          renderer.resetStyle();
          await renderer.ensureStyleImages();
          await _addMarkerGroupLayers(renderer);
        }

        // Force redraw after adding layers
        await _markerRenderer.redraw();
        await _markerRenderer.drawDragLayer();
        await _circles.redraw();
        await _lines.redraw();
        // The polygon sources are new and empty on every style.
        await _polygons.fill.redraw();
        await _polygons.outline.redraw();
        await _rasters.onPostProcess();
        await _groundController.reapplyStyle();
        if (!_disposed && notify) notifyStyleLoaded();
      });

  /// The renderers of the registered groups, the main markers' excluded.
  List<MapLibreMarkerOverlayRenderer> get _markerGroupRenderers => [
    for (final controller in markerEventControllers)
      if (controller.renderer case final MapLibreMarkerOverlayRenderer renderer
          when !identical(renderer, _markerRenderer))
        renderer,
  ];

  /// グループのソースと層（通常とドラッグ）を足して描き直す。android-sdk の
  /// `registerMarkerEventController` / `setupStyle` の同じ手順。
  Future<void> _addMarkerGroupLayers(
    MapLibreMarkerOverlayRenderer renderer,
  ) async {
    await ensureGeoJsonSource(renderer.markerLayer.sourceId);
    await MapLibreOverlayStacking.add(
      map,
      renderer.markerLayer.layer,
      MapLibreOverlayStacking.key(OverlayKind.Marker),
    );
    await ensureGeoJsonSource(renderer.dragLayer.sourceId);
    await MapLibreOverlayStacking.add(
      map,
      renderer.dragLayer.layer,
      MapLibreOverlayStacking.MARKER_DRAG,
    );
    await renderer.redraw();
    await renderer.drawDragLayer();
  }

  /// ポリゴンの z 順は**レイヤーを z 値ごとに用意して**表現する。MapLibre には
  /// フィーチャー単位の z 指定が無く、レイヤーの並び順だけが順序を決めるため。
  Future<void> ensurePolygonZLayers() async {
    final fillSourceId = _polygons.fill.layer.sourceId;
    final outlineSourceId = _polygons.outline.layer.sourceId;
    final zSet = {
      for (final entity in _polygonController.polygonManager.allEntities())
        entity.state.zIndex,
    };

    // Remove stale z-indexed layers we previously created
    for (final z in _polygonZLayers.difference(zSet)) {
      await MapLibreOverlayStacking.remove(map, 'polygon-outline-layer-$z');
      await MapLibreOverlayStacking.remove(map, 'polygon-fill-layer-$z');
    }

    for (final z in zSet.toList()..sort()) {
      final key = MapLibreOverlayStacking.key(OverlayKind.Polygon, z);
      await MapLibreOverlayStacking.add(
        map,
        MapLibreLayer(
          id: 'polygon-fill-layer-$z',
          sourceId: fillSourceId,
          properties: const ml.FillLayerProperties(
            fillColor: ['get', 'fillColor'],
          ),
          filter: [
            '==',
            ['get', 'zIndex'],
            z,
          ],
        ),
        key,
      );
      // 塗りの直後（同じ鍵なら後から入れたものが上）。
      await MapLibreOverlayStacking.add(
        map,
        MapLibreLayer(
          id: 'polygon-outline-layer-$z',
          sourceId: outlineSourceId,
          properties: const ml.LineLayerProperties(
            lineJoin: 'round',
            lineCap: 'round',
            lineColor: ['get', 'strokeColor'],
            lineWidth: ['get', 'strokeWidth'],
          ),
          filter: [
            '==',
            ['get', 'zIndex'],
            z,
          ],
        ),
        key,
      );
    }
    _polygonZLayers
      ..clear()
      ..addAll(zSet);
  }
}
