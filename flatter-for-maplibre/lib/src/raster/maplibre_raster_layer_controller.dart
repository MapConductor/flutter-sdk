import 'dart:async';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'maplibre_raster_header_injector.dart';
import 'maplibre_raster_layer_overlay_renderer.dart';

class MapLibreRasterLayerController
    extends RasterLayerController<MapLibreRasterLayerHandle> {
  MapLibreRasterLayerController({
    RasterLayerManagerInterface<MapLibreRasterLayerHandle>? rasterLayerManager,
    required MapLibreRasterLayerOverlayRenderer renderer,
  }) : super(
         rasterLayerManager:
             rasterLayerManager ??
             RasterLayerManager<MapLibreRasterLayerHandle>(),
         renderer: renderer,
       );

  /// ヘッダはレイヤを足す**前に**登録する。あとからだと最初のタイル要求が
  /// ヘッダ無しで飛び、認証が要るサーバでは初回だけ 401 になる。
  @override
  Future<void> add(List<RasterLayerState> data) async {
    // Layers put on with upsert (mountRasterLayer) survive the composition,
    // so their rules stay registered too.
    final ids = {for (final state in data) state.id};
    final preserved = [
      for (final entity in rasterLayerManager.allEntities())
        if (!ids.contains(entity.state.id) && preserveOnComposition(entity))
          entity.state,
    ];
    await MapLibreRasterHeaderInjector.apply([...data, ...preserved], this);
    await super.add(data);
  }

  @override
  Future<void> update(RasterLayerState state) async {
    final merged = [
      for (final entity in rasterLayerManager.allEntities())
        entity.state.id == state.id ? state : entity.state,
    ];
    await MapLibreRasterHeaderInjector.apply(merged, this);
    await super.update(state);
  }

  /// android-sdk applies headers only in add/update; mountRasterLayer goes
  /// through upsert, so its headers are registered here as well.
  @override
  Future<void> upsert(RasterLayerState state) async {
    final merged = [
      for (final entity in rasterLayerManager.allEntities())
        if (entity.state.id != state.id) entity.state,
      state,
    ];
    await MapLibreRasterHeaderInjector.apply(merged, this);
    await super.upsert(state);
  }

  @override
  Future<void> removeById(String id) async {
    await super.removeById(id);
    await MapLibreRasterHeaderInjector.apply([
      for (final entity in rasterLayerManager.allEntities()) entity.state,
    ], this);
  }

  @override
  Future<void> clear() async {
    await MapLibreRasterHeaderInjector.remove(this);
    await super.clear();
  }

  @override
  void destroy() {
    unawaited(MapLibreRasterHeaderInjector.remove(this));
    super.destroy();
  }
}
