import '../features/geo_rect_bounds.dart';
import 'abstract_marker_rendering_strategy.dart';
import 'marker.dart';
import 'marker_entity.dart';
import 'marker_manager.dart';
import 'marker_overlay_renderer_interface.dart';

/// Maintains offscreen states and reconciles the renderer's visible handles.
abstract class AbstractViewportStrategy<ActualMarker>
    extends AbstractMarkerRenderingStrategy<ActualMarker> {
  AbstractViewportStrategy({required super.defaultIcon});

  @override
  final markerManager = MarkerManager<ActualMarker>();

  BitmapIcon _iconOf(MarkerState state) =>
      state.icon?.toBitmapIcon() ?? defaultMarkerIcon;

  @override
  Future<bool> onAdd(List<MarkerState> data, GeoRectBounds viewport,
      MarkerOverlayRendererInterface<ActualMarker> renderer) {
    final requested = {for (final state in data) state.id: state};
    return semaphore.withLock(() async {
      final removed = markerManager
          .allEntities()
          .where((entity) => !requested.containsKey(entity.state.id))
          .map((entity) => entity.state.id)
          .toList();
      await _reconcile(requested, removed, viewport, renderer);
      return true;
    });
  }

  @override
  Future<bool> onUpdate(MarkerState state, GeoRectBounds viewport,
          MarkerOverlayRendererInterface<ActualMarker> renderer) =>
      semaphore.withLock(() async {
        if (markerManager.hasEntity(state.id)) {
          await _reconcile({state.id: state}, const [], viewport, renderer);
        }
        return true;
      });

  Future<void> _reconcile(
      Map<String, MarkerState> requested,
      List<String> removed,
      GeoRectBounds viewport,
      MarkerOverlayRendererInterface<ActualMarker> renderer) async {
    final removals = <String, MarkerEntityInterface<ActualMarker>>{};
    final additions = <MarkerOverlayRendererInterfaceAddParamsInterface>[];
    final changes = <MarkerOverlayRendererInterfaceChangeParamsInterface<ActualMarker>>[];
    final unchanged = <MarkerEntityInterface<ActualMarker>>[];
    for (final id in removed) {
      final entity = markerManager.getEntity(id);
      if (entity?.marker != null) removals[id] = entity!;
    }
    for (final state in requested.values) {
      final previous = markerManager.getEntity(state.id);
      final marker = previous?.marker;
      if (!viewport.contains(state.position)) {
        if (marker != null) removals[state.id] = previous!;
        unchanged.add(MarkerEntity(marker: null, state: state));
      } else if (marker == null) {
        additions
            .add(MarkerOverlayRendererInterfaceAddParamsInterface(state: state, bitmapIcon: _iconOf(state)));
      } else {
        final current = MarkerEntity(
            marker: marker,
            state: state,
            visible: previous!.visible,
            isRendered: true);
        if (previous is MarkerEntity<ActualMarker> &&
            previous.fingerPrint == current.fingerPrint &&
            previous.iconRevision == current.iconRevision) {
          unchanged.add(current);
        } else {
          changes.add(MarkerOverlayRendererInterfaceChangeParamsInterface(
              current: current, prev: previous, bitmapIcon: _iconOf(state)));
        }
      }
    }

    if (removals.isNotEmpty) await renderer.onRemove(removals.values.toList());
    removed.forEach(markerManager.removeEntity);
    unchanged.forEach(markerManager.registerEntity);

    if (additions.isNotEmpty) {
      final handles = await renderer.onAdd(additions);
      _checkResult(additions.length, handles.length);
      for (var i = 0; i < handles.length; i++) {
        markerManager.registerEntity(MarkerEntity(
            marker: handles[i],
            state: additions[i].state,
            isRendered: handles[i] != null));
      }
    }
    if (changes.isNotEmpty) {
      final handles = await renderer.onChange(changes);
      _checkResult(changes.length, handles.length);
      for (var i = 0; i < handles.length; i++) {
        final handle = handles[i];
        if (handle == null) continue;
        final entity = changes[i].current;
        markerManager.registerEntity(MarkerEntity(
            marker: handle,
            state: entity.state,
            visible: entity.visible,
            isRendered: true));
      }
    }
    await renderer.onPostProcess();
  }

  void _checkResult(int requested, int actual) {
    if (requested != actual) {
      throw StateError(
          'Renderer returned $actual handles for $requested requests');
    }
  }
}
