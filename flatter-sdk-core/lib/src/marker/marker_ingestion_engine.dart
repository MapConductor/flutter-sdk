import 'marker.dart';
import 'marker_entity.dart';
import 'marker_manager.dart';
import 'marker_overlay_renderer_interface.dart';

class MarkerIngestionEngineResult {
  const MarkerIngestionEngineResult(
      {required this.tiledDataChanged, required this.hasTiledMarkers});

  final bool tiledDataChanged;
  final bool hasTiledMarkers;
}

/// Reconciles marker state, native handles and tile membership. The caller
/// serializes ingestion with camera, update and clear operations.
abstract final class MarkerIngestionEngine {
  static Future<MarkerIngestionEngineResult> ingest<ActualMarker>({
    required List<MarkerState> data,
    required MarkerManager<ActualMarker> markerManager,
    required MarkerOverlayRendererInterface<ActualMarker> renderer,
    required BitmapIcon defaultMarkerIcon,
    required bool tilingEnabled,
    required Set<String> tiledMarkerIds,
    required bool Function(MarkerState) shouldTile,
  }) =>
      ingestWithOptions(
          data: data,
          markerManager: markerManager,
          renderer: renderer,
          defaultMarkerIcon: defaultMarkerIcon,
          tilingEnabled: tilingEnabled,
          tiledMarkerIds: tiledMarkerIds,
          shouldTile: shouldTile);

  // Partial updates and disposal cancellation are controller implementation details.
  static Future<MarkerIngestionEngineResult> ingestWithOptions<ActualMarker>({
    required List<MarkerState> data,
    required MarkerManager<ActualMarker> markerManager,
    required MarkerOverlayRendererInterface<ActualMarker> renderer,
    required BitmapIcon defaultMarkerIcon,
    required bool tilingEnabled,
    required Set<String> tiledMarkerIds,
    required bool Function(MarkerState) shouldTile,
    bool removeMissing = true,
    bool Function()? isCancelled,
  }) async {
    final requested = {for (final state in data) state.id: state};
    final removed = <MarkerEntityInterface<ActualMarker>>[];
    final missing = <String>[];
    final tiled = <MarkerEntityInterface<ActualMarker>>[];
    final unchanged = <MarkerEntityInterface<ActualMarker>>[];
    final added = <MarkerOverlayRendererInterfaceAddParamsInterface>[];
    final changed = <MarkerOverlayRendererInterfaceChangeParamsInterface<ActualMarker>>[];
    var tiledDataChanged = false;

    bool cancelled() => isCancelled?.call() ?? false;
    BitmapIcon iconOf(MarkerState state) =>
        state.icon?.toBitmapIcon() ?? defaultMarkerIcon;
    MarkerIngestionEngineResult result() => MarkerIngestionEngineResult(
        tiledDataChanged: tiledDataChanged,
        hasTiledMarkers: tiledMarkerIds.isNotEmpty);

    for (final state in requested.values) {
      final previous = markerManager.getEntity(state.id);
      final wantsTiled = tilingEnabled && shouldTile(state);
      final wasTiled = tiledMarkerIds.contains(state.id);
      final current = MarkerEntity<ActualMarker>(
          marker: wantsTiled ? null : previous?.marker,
          state: state,
          visible: previous?.visible ?? true,
          isRendered: true,
          tiling: wantsTiled);
      final sameDrawing = previous is MarkerEntity<ActualMarker> &&
          previous.fingerPrint == current.fingerPrint &&
          previous.iconRevision == current.iconRevision;
      if (wantsTiled) {
        if (wasTiled && sameDrawing) {
          if (!identical(previous.state, state)) unchanged.add(current);
        } else {
          if (previous?.marker != null) removed.add(previous!);
          tiled.add(current);
        }
      } else if (previous == null || previous.marker == null) {
        added.add(MarkerOverlayRendererInterfaceAddParamsInterface(state: state, bitmapIcon: iconOf(state)));
      } else if (sameDrawing && !wasTiled) {
        if (!identical(previous.state, state)) unchanged.add(current);
      } else {
        changed.add(MarkerOverlayRendererInterfaceChangeParamsInterface(
            current: current, prev: previous, bitmapIcon: iconOf(state)));
      }
    }

    if (removeMissing) {
      for (final entity in markerManager.allEntities()) {
        if (requested.containsKey(entity.state.id)) continue;
        missing.add(entity.state.id);
        if (entity.marker != null) removed.add(entity);
      }
    }

    if (cancelled()) return result();
    if (removed.isNotEmpty) await renderer.onRemove(removed);
    if (cancelled()) return result();
    for (final id in missing) {
      markerManager.removeEntity(id);
      if (tiledMarkerIds.remove(id)) tiledDataChanged = true;
    }
    for (final entity in tiled) {
      markerManager.registerEntity(entity);
      tiledMarkerIds.add(entity.state.id);
      tiledDataChanged = true;
    }
    for (final entity in unchanged) {
      markerManager.rebindEntity(entity);
    }

    if (added.isNotEmpty) {
      final handles = await renderer.onAdd(added);
      _checkCount(added.length, handles.length);
      final entities = <MarkerEntityInterface<ActualMarker>>[];
      for (var i = 0; i < handles.length; i++) {
        final handle = handles[i];
        if (handle == null) continue;
        final state = added[i].state;
        entities.add(MarkerEntity(
            marker: handle,
            state: state,
            visible: markerManager.getEntity(state.id)?.visible ?? true,
            isRendered: true));
      }
      if (cancelled()) {
        if (entities.isNotEmpty) await renderer.onRemove(entities);
        return result();
      }
      for (final entity in entities) {
        markerManager.registerEntity(entity);
        if (tiledMarkerIds.remove(entity.state.id)) tiledDataChanged = true;
      }
      for (final entity in entities) {
        if (cancelled()) return result();
        if (entity.state.getAnimation() != null)
          await renderer.onAnimate(entity);
      }
    }

    if (changed.isNotEmpty && !cancelled()) {
      final handles = await renderer.onChange(changed);
      _checkCount(changed.length, handles.length);
      final applied = <(
        MarkerOverlayRendererInterfaceChangeParamsInterface<ActualMarker>,
        MarkerEntityInterface<ActualMarker>
      )>[];
      for (var i = 0; i < handles.length; i++) {
        final handle = handles[i];
        if (handle == null) continue;
        final params = changed[i];
        applied.add((
          params,
          MarkerEntity(
              marker: handle,
              state: params.current.state,
              visible: params.current.visible,
              isRendered: true)
        ));
      }
      if (cancelled()) {
        if (applied.isNotEmpty) {
          await renderer.onRemove(applied.map((item) => item.$2).toList());
        }
        return result();
      }
      for (final (_, entity) in applied) {
        markerManager.registerEntity(entity);
        if (tiledMarkerIds.remove(entity.state.id)) tiledDataChanged = true;
      }
      for (final (params, entity) in applied) {
        if (cancelled()) return result();
        if (params.prev.fingerPrint.animation != entity.fingerPrint.animation &&
            entity.state.getAnimation() != null)
          await renderer.onAnimate(entity);
      }
    }

    if (!cancelled()) await renderer.onPostProcess();
    return result();
  }

  static void _checkCount(int expected, int actual) {
    if (expected != actual) {
      throw StateError(
          'Renderer returned $actual handles for $expected requests');
    }
  }
}
