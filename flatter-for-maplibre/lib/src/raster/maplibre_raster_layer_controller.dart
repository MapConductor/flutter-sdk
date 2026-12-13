import 'dart:async';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'maplibre_raster_header_injector.dart';
import 'maplibre_raster_layer_overlay_renderer.dart';

class MapLibreRasterLayerController
    extends RasterLayerController<MapLibreRasterLayerHandle> {
  MapLibreRasterLayerController({
    RasterLayerManagerInterface<MapLibreRasterLayerHandle>? rasterLayerManager,
    required this.renderer,
  }) : super(
         rasterLayerManager:
             rasterLayerManager ??
             RasterLayerManager<MapLibreRasterLayerHandle>(),
         renderer: renderer,
       );

  @override
  final MapLibreRasterLayerOverlayRenderer renderer;

  /// [upsert] で載せたレイヤ（マーカータイル、`mountRasterLayer`）。
  ///
  /// 規則は登録元ごとに 1 組で、[add] は渡された一式で置き換える。アプリのレイヤだけで
  /// 置き換えると upsert 側のレイヤのヘッダが消えるので、ここに覚えておいて毎回足す。
  /// android-for-maplibre / ios-sdk の `upserted` と同じ。
  final _upserted = <String, RasterLayerState>{};

  /// ヘッダはレイヤを足す**前に**登録する。あとからだと最初のタイル要求が
  /// ヘッダ無しで飛び、認証が要るサーバでは初回だけ 401 になる。
  @override
  Future<void> add(List<RasterLayerState> data) async {
    await _applyHeaders(data);
    await super.add(data);
  }

  @override
  Future<void> update(RasterLayerState state) async {
    await _applyHeaders([
      for (final app in _appStates()) app.id == state.id ? state : app,
    ]);
    await super.update(state);
  }

  @override
  Future<void> upsert(RasterLayerState state) async {
    _upserted[state.id] = state;
    await _applyHeaders(_appStates());
    await super.upsert(state);
  }

  @override
  Future<void> removeById(String id) async {
    await super.removeById(id);
    _upserted.remove(id);
    await _applyHeaders(_appStates());
  }

  @override
  Future<void> clear() async {
    _upserted.clear();
    await MapLibreRasterHeaderInjector.remove(this);
    await super.clear();
  }

  @override
  void destroy() {
    _upserted.clear();
    unawaited(MapLibreRasterHeaderInjector.remove(this));
    super.destroy();
  }

  /// いま載っているアプリ側（[add] で渡された）のレイヤ。
  List<RasterLayerState> _appStates() => [
    for (final entity in rasterLayerManager.allEntities())
      if (!_upserted.containsKey(entity.state.id)) entity.state,
  ];

  /// アプリ側の一式に upsert 側を足して登録する。
  Future<void> _applyHeaders(List<RasterLayerState> app) {
    final ids = {for (final state in app) state.id};
    return MapLibreRasterHeaderInjector.apply([
      ...app,
      for (final state in _upserted.values)
        if (!ids.contains(state.id)) state,
    ], this);
  }
}
