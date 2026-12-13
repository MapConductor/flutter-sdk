import 'local_tile_server.dart';

abstract final class TileServerRegistry {
  static LocalTileServer? _server;
  static Future<LocalTileServer>? _starting;
  static bool _forceNoStoreCache = false;

  static Future<LocalTileServer> get({bool? forceNoStoreCache}) async {
    if (forceNoStoreCache != null) setForceNoStoreCache(forceNoStoreCache);
    final existing = _server;
    if (existing != null && existing.isRunning()) return existing;
    return _starting ??= _start();
  }

  static Future<LocalTileServer> _start() async {
    try {
      final server = await LocalTileServer.startServer(
          forceNoStoreCache: _forceNoStoreCache);
      server.setForceNoStoreCache(_forceNoStoreCache);
      return _server = server;
    } finally {
      _starting = null;
    }
  }

  static void setForceNoStoreCache(bool value) {
    _forceNoStoreCache = value;
    _server?.setForceNoStoreCache(value);
  }

  static Future<void> warmup() async {
    await get();
  }
}
