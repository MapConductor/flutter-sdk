import 'dart:async';

import '../mutex.dart';
import '../raster/raster_layer.dart';
import '../raster/raster_layer_source.dart';
import 'marker_tile_raster_layer_callback.dart';
import '../shapetile/tiled_shape_overlay_controller.dart';
import '../tileserver/local_tile_server.dart';
import 'marker.dart';
import 'marker_entity.dart';
import 'marker_icon.dart';
import 'marker_manager.dart';
import 'marker_tile_renderer.dart';
import 'marker_tiling_options.dart';

/// Owns a local marker tile route and publishes versioned templates to the map.
class MarkerTileSet implements ShapeTilingSupport<MarkerState> {
  MarkerTileSet({
    required this.server,
    required MarkerIconInterface defaultIcon,
    this.options = MarkerTilingOptions.Default,
    this.onTemplateChanged,
    MarkerTileRasterLayerCallback? rasterLayerCallback,
    int tileSize = 256,
  })  : routeId = 'markers-${++_nextRouteId}',
        _rasterLayerCallback = rasterLayerCallback {
    renderer = MarkerTileRenderer(
      markerManager: _manager,
      defaultIcon: defaultIcon,
      options: options,
      tileSize: tileSize,
    );
  }

  static int _nextRouteId = 0;
  final String routeId;
  final LocalTileServer server;
  final MarkerTilingOptions options;
  final FutureOr<void> Function(String? template)? onTemplateChanged;
  MarkerTileRasterLayerCallback? _rasterLayerCallback;

  void setRasterLayerCallback(MarkerTileRasterLayerCallback? callback) {
    _rasterLayerCallback = callback;
  }
  final _manager = MarkerManager<Object>();
  late final MarkerTileRenderer<Object> renderer;
  Timer? _timer;
  final _publication = Mutex();
  String? _publishedTemplate;
  bool _registered = false;
  bool _disposed = false;

  static bool canTile(MarkerState state) =>
      !state.draggable && state.getAnimation() == null;

  String? get template => _registered
      ? server.urlTemplate(routeId, renderer.tileSize,
          cacheKey: _manager.revision.toString())
      : null;

  @override
  Future<Set<String>> route(List<MarkerState> data) async {
    final eligible = eligibleIds(data);
    await syncTiles(data.where((state) => eligible.contains(state.id)));
    return eligible;
  }

  Set<String> eligibleIds(List<MarkerState> data) {
    if (_disposed) return {};
    final eligible = {
      for (final state in data) state.id: state,
    }..removeWhere((_, state) => !canTile(state));
    return options.shouldUseTiles(eligible.length) ? eligible.keys.toSet() : {};
  }

  Future<void> syncTiles(Iterable<MarkerState> states) async {
    if (_disposed) return;
    final requested = {for (final state in states) state.id: state};
    if (requested.isEmpty) {
      await clear();
      return;
    }
    for (final entity in _manager.allEntities()) {
      if (!requested.containsKey(entity.state.id)) {
        _manager.removeEntity(entity.state.id);
      }
    }
    requested.values.forEach(_register);
    _timer?.cancel();
    _timer = null;
    if (!_registered) {
      server.register(routeId, renderer);
      _registered = true;
    }
    await _publish();
  }

  Future<void> _publish() => _publication.withLock(() async {
        final next = template;
        if (next == _publishedTemplate) return;
        await onTemplateChanged?.call(next);
        await _rasterLayerCallback?.onRasterLayerUpdate(next == null
            ? null
            : RasterLayerState(
                id: 'marker-tiles',
                source: RasterLayerSource.UrlTemplate(
                    template: next, tileSize: renderer.tileSize)));
        _publishedTemplate = next;
      });

  bool _register(MarkerState state) {
    final previous = _manager.getEntity(state.id);
    final entity = MarkerEntity<Object>(
        marker: null, state: state, tiling: true, isRendered: true);
    final changed = previous is! MarkerEntity<Object> ||
        previous.fingerPrint != entity.fingerPrint ||
        previous.iconRevision != entity.iconRevision;
    if (changed || !identical(previous.state, state)) {
      if (changed) {
        _manager.registerEntity(entity);
      } else {
        _manager.rebindEntity(entity);
      }
    }
    return changed;
  }

  @override
  List<MarkerState> tiledStates() =>
      _manager.allEntities().map((entity) => entity.state).toList();

  @override
  bool isTiled(String id) => _manager.hasEntity(id);

  @override
  void update(MarkerState state) {
    if (!isTiled(state.id)) return;
    if (_register(state)) _schedulePublish();
  }

  @override
  Future<void> reorder(MarkerState state) async => update(state);

  @override
  void remove(String id) {
    if (_manager.removeEntity(id) != null) _schedulePublish();
  }

  void _schedulePublish() {
    _timer ??=
        Timer(const Duration(milliseconds: 16), () => unawaited(flush()));
  }

  Future<void> flush() async {
    _timer?.cancel();
    _timer = null;
    if (_manager.allEntities().isEmpty) {
      await clear();
    } else {
      await _publish();
    }
  }

  @override
  Future<void> clear() async {
    _reset();
    await _publish();
  }

  void _reset() {
    _timer?.cancel();
    _timer = null;
    if (_registered) server.unregister(routeId);
    _registered = false;
    _manager.clear();
    renderer.invalidate();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(clear());
  }
}
