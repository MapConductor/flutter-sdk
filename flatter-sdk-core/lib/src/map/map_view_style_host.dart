import '../controller/base_map_view_controller.dart';
import '../raster/raster_layer.dart';
import '../tileserver/local_tile_server.dart';
import '../tileserver/tile_server_registry.dart';
import 'map_diagnostics.dart';
import 'map_service_registry.dart';
import 'map_view_style.dart';
import 'vector_style_support.dart';

class MapViewStyleHost implements MapStyleHost {
  MapViewStyleHost(this.serviceRegistry, this._controller);

  @override
  final MapServiceRegistry serviceRegistry;
  final BaseMapViewController _controller;
  MapStyleInstallation? _installation;
  String? _installedKey;
  void Function(List<String>)? _diagnosticsHandler;
  int _refusedUpdates = 0;
  static const _churnThreshold = 5;

  void apply(MapViewStyle? style,
      {void Function(List<String>)? onDiagnostics}) {
    _diagnosticsHandler = onDiagnostics;
    if (style == null) {
      dispose();
      return;
    }
    final current = _installation;
    if (current == null) {
      _installation = style.install(this);
      _installedKey = style.key;
      return;
    }
    if (_installedKey == style.key) return;
    if (current.update(style)) {
      _installedKey = style.key;
      _refusedUpdates = 0;
      return;
    }
    if (++_refusedUpdates == _churnThreshold) {
      MapDiagnostics.sink.log(
        'style: the installed style has refused $_churnThreshold updates in a row, '
        'so the map is being rebuilt on every change. Keep the same rasteriser instance.',
      );
    }
    _installation = null;
    _installedKey = null;
    current.dispose();
    _installation = style.install(this);
    _installedKey = style.key;
  }

  void dispose() {
    final current = _installation;
    _installation = null;
    _installedKey = null;
    _refusedUpdates = 0;
    current?.dispose();
  }

  @override
  Future<LocalTileServer> get tileServer => TileServerRegistry.get();

  @override
  String? get vectorStyleUrl =>
      serviceRegistry.get(VectorStyleSupportKey)?.currentStyleUrl;

  @override
  MapStyleInstallation onStyleLoaded(void Function() block) =>
      MapStyleInstallation.of(_controller.addStyleLoadedListener(block));

  @override
  Future<void> upsertRaster(RasterLayerState state) =>
      _controller.mountRasterLayer(state);

  @override
  Future<void> removeRaster(String id) => _controller.unmountRasterLayer(id);

  @override
  void report(List<String> diagnostics) {
    if (diagnostics.isEmpty) return;
    final handler = _diagnosticsHandler;
    if (handler != null) {
      handler(diagnostics);
      return;
    }
    for (final item in diagnostics) {
      MapDiagnostics.sink.log('style: $item');
    }
  }
}
