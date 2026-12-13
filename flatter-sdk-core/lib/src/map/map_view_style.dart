import '../raster/raster_layer.dart';
import '../tileserver/local_tile_server.dart';
import 'map_service_registry.dart';

abstract interface class MapViewStyle {
  String get key;
  MapStyleInstallation install(MapStyleHost host);
}

abstract class MapStyleInstallation {
  const MapStyleInstallation();
  static const NONE = _EmptyStyleInstallation();
  static MapStyleInstallation of(void Function() dispose) =>
      _CallbackStyleInstallation(dispose);

  void dispose();
  bool update(MapViewStyle next) => false;
}

class _EmptyStyleInstallation extends MapStyleInstallation {
  const _EmptyStyleInstallation();
  @override
  void dispose() {}
}

class _CallbackStyleInstallation extends MapStyleInstallation {
  _CallbackStyleInstallation(this._dispose);
  void Function()? _dispose;

  @override
  void dispose() {
    final dispose = _dispose;
    _dispose = null;
    dispose?.call();
  }
}

abstract interface class MapStyleHost {
  MapServiceRegistry get serviceRegistry;
  Future<LocalTileServer> get tileServer;
  String? get vectorStyleUrl;
  MapStyleInstallation onStyleLoaded(void Function() block);
  Future<void> upsertRaster(RasterLayerState state);
  Future<void> removeRaster(String id);
  void report(List<String> diagnostics);
}
