import 'dart:async';
import 'package:flatter_sdk_core/flatter_sdk_core.dart';

import '../maplibre_shape_overlay_renderer.dart' show MapLibreActualMarker;

class MapLibreMarkerController
    extends AbstractMarkerController<MapLibreActualMarker> {
  MapLibreMarkerController({
    required super.markerManager,
    required super.renderer,
    required super.defaultIcon,
    super.markerTileSet,
  });

  void setRasterLayerCallback(MarkerTileRasterLayerCallback? callback) {
    markerTileSet?.setRasterLayerCallback(callback);
  }

  final _watched = Expando<ImageLoadingMarkerIcon>();

  // Direct composition also needs to redraw images outside a widget scope.
  void _watchImage(MarkerState state) {
    final icon = state.icon;
    if (icon is! ImageLoadingMarkerIcon || identical(_watched[state], icon))
      return;
    _watched[state] = icon;
    icon.whenImageLoaded(() {
      if (identical(state.icon, icon) &&
          identical(getEntity(state.id)?.state, state)) {
        unawaited(update(state));
      }
    });
  }

  @override
  Future<void> add(List<MarkerState> data) async {
    final pending = [
      for (final state in data)
        if (state.icon is ImageLoadingMarkerIcon) (state, state.iconRevision),
    ];
    await super.add(data);
    for (final (state, revision) in pending) {
      if (state.iconRevision != revision) {
        if (identical(getEntity(state.id)?.state, state)) await update(state);
      } else {
        _watchImage(state);
      }
    }
  }

  Future<void> commitDrag(MarkerState state) => super.update(state);

  @override
  Future<void> update(MarkerState state) async {
    if (isDragging(state)) return;
    final revision = state.iconRevision;
    await super.update(state);
    if (revision != state.iconRevision &&
        identical(getEntity(state.id)?.state, state))
      await super.update(state);
    _watchImage(state);
  }
}
