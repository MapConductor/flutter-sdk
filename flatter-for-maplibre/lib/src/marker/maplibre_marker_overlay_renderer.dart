import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart' show PlatformException;

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

import '../maplibre_map_view_holder.dart';
import '../maplibre_overlay_stacking.dart';
import '../maplibre_shape_overlay_renderer.dart';

part 'marker_layer.dart';
part 'marker_drag_layer.dart';

/// android-sdk の `MapLibreMarkerOverlayRenderer.Prop`。
abstract final class MapLibreMarkerOverlayRendererProp {
  static const ICON_ID = 'icon_id';
  static const DEFAULT_MARKER_ID = 'default';
  static const SCALE = 'scale';
  static const ICON_ANCHOR = 'icon-offset';
  static const Z_INDEX = 'zIndex';

  /// maplibre_gl drags features whose `draggable` property is true.
  static const DRAGGABLE = 'draggable';
}

/// android-sdk の `MapLibreMarkerOverlayRenderer.IconAnchor`。
abstract final class MapLibreMarkerOverlayRendererIconAnchor {
  static const CENTER = 'center';
  static const LEFT = 'left';
  static const RIGHT = 'right';
  static const BOTTOM = 'bottom';
  static const TOP_LEFT = 'top-left';
  static const TOP_RIGHT = 'top-right';
  static const BOTTOM_LEFT = 'bottom-left';
  static const BOTTOM_RIGHT = 'bottom-right';
}

/// android-sdk の `MapLibreMarkerOverlayRenderer.IconTranslateAnchor`。
abstract final class MapLibreMarkerOverlayRendererIconTranslateAnchor {
  static const MAP = 'map';
  static const VIEWPORT = 'viewport';
}

class MapLibreMarkerOverlayRenderer
    extends AbstractMarkerOverlayRenderer<MapLibreActualMarker> {
  MapLibreMarkerOverlayRenderer({
    required this.holder,
    required this.markerManager,
    required this.markerLayer,
    required this.dragLayer,
  });

  @override
  final MapLibreMapViewHolderInterface holder;
  final MarkerManager<MapLibreActualMarker> markerManager;
  final MarkerLayer markerLayer;
  final MarkerDragLayer dragLayer;
  ml.MapLibreMapController get map => holder.map;

  /// Style image ids by bitmap. maplibre_gl takes PNG bytes per id.
  final _images = Map<BitmapIcon, String>.identity();

  /// Image ids handed out while the style was loading: maplibre_gl refuses
  /// `addImage` then (STYLE_NOT_READY; always on the web, which reloads
  /// asynchronously). They are added before the next draw instead of dropping
  /// the marker.
  final _pendingImages = <String>{};
  // Shared by every renderer: a map's style images are one namespace, and
  // each strategy group (clustering) has a renderer of its own.
  static var _nextImageId = 0;

  /// The bitmap each native marker shows, for the animation overlay.
  final _bitmaps = <String, BitmapIcon>{};
  bool _disposed = false;
  final _drawing = Mutex();

  @override
  BitmapIcon? animationIcon(
    MarkerEntityInterface<MapLibreActualMarker> entity,
  ) => _bitmaps[entity.state.id];

  @override
  Future<Offset> animationScreenOffset(GeoPointInterface target) =>
      holder.toScreenOffsetAsync(target);

  /// Ensure marker images exist on the current style (used after style reload).
  Future<void> ensureStyleImages() async {
    final used = <BitmapIcon>{
      for (final entity in markerManager.allEntities())
        if (entity.marker != null)
          if (_bitmaps[entity.state.id] case final icon?) icon,
    };
    _images.removeWhere((icon, _) => !used.contains(icon));
    _pendingImages.removeWhere((id) => !_images.containsValue(id));
    for (final MapEntry(key: icon, value: id) in _images.entries.toList()) {
      _pendingImages.remove(id);
      await _addImage(id, icon);
    }
  }

  /// Adds the images [_pendingImages] holds, before a draw uses them.
  Future<void> _addPendingImages() async {
    if (_pendingImages.isEmpty) return;
    for (final MapEntry(key: icon, value: id) in _images.entries.toList()) {
      if (_pendingImages.remove(id)) await _addImage(id, icon);
    }
  }

  Future<String?> _imageIdOf(BitmapIcon icon) async {
    final known = _images[icon];
    if (known != null) return known;
    final id = 'mc-marker-image-${++_nextImageId}';
    if (!await _addImage(id, icon)) return null;
    _images[icon] = id;
    return id;
  }

  Future<bool> _addImage(String id, BitmapIcon icon) async {
    final bytes = icon.bitmap;
    if (bytes.length < 24 || icon.size.width <= 0 || icon.size.height <= 0) {
      return false;
    }
    final width = ByteData.sublistView(bytes).getUint32(16);
    if (width <= 0) return false;
    try {
      await map.addImage(id, bytes, false, width / icon.size.width);
    } on PlatformException catch (error) {
      if (error.code != 'STYLE_NOT_READY') return false;
      _pendingImages.add(id);
    } catch (_) {
      return false;
    }
    return true;
  }

  List<double> _createIconOffset(BitmapIcon icon) => [
    -(icon.size.width * icon.anchor.dx),
    -(icon.size.height * icon.anchor.dy),
  ];

  Future<MapLibreActualMarker?> _buildFeature(
    MarkerState state,
    BitmapIcon icon, {
    GeoPointInterface? position,
  }) async {
    final entry = animationEntry(state.id);
    if (entry != null &&
        (!identical(entry.state, state) ||
            state.getAnimation() != entry.animation)) {
      cancelAnimation(state.id);
    }
    final imageId = await _imageIdOf(icon);
    if (imageId == null) return null;
    _bitmaps[state.id] = icon;
    return mapLibreFeature(
      'marker-${state.id}',
      'Point',
      coordinatesOf(position ?? state.position),
      {
        MapLibreMarkerOverlayRendererProp.ICON_ID: imageId,
        MapLibreMarkerOverlayRendererProp.ICON_ANCHOR: _createIconOffset(icon),
        MapLibreMarkerOverlayRendererProp.Z_INDEX: drawOrderOf(state),
        MapLibreMarkerOverlayRendererProp.DRAGGABLE: state.draggable,
      },
    );
  }

  @override
  void setMarkerVisible(
    MarkerEntityInterface<MapLibreActualMarker> markerEntity,
    bool visible,
  ) {
    markerEntity.visible = visible;
    unawaited(redraw());
  }

  @override
  Future<void> setMarkerPosition(
    MarkerEntityInterface<MapLibreActualMarker> markerEntity,
    GeoPoint position,
  ) async {
    final marker = markerEntity.marker;
    if (marker == null || _disposed) return;
    final props = Map<String, Object>.from(marker['properties']! as Map);
    props[MapLibreMarkerOverlayRendererProp.Z_INDEX] = MarkerDrawOrder.of(
      markerEntity.state.zIndex,
      position,
      frame: drawOrderFrame,
    );
    markerEntity.marker = mapLibreFeature(
      'marker-${markerEntity.state.id}',
      'Point',
      coordinatesOf(position),
      props,
    );
    await redraw();
  }

  @override
  Future<List<MapLibreActualMarker?>> onAdd(List<MarkerOverlayRendererInterfaceAddParamsInterface> data) async {
    final result = <MapLibreActualMarker?>[];
    for (final params in data) {
      result.add(await _buildFeature(params.state, params.bitmapIcon));
    }
    return result;
  }

  @override
  Future<List<MapLibreActualMarker?>> onChange(
    List<MarkerOverlayRendererInterfaceChangeParamsInterface<MapLibreActualMarker>> data,
  ) async {
    final result = <MapLibreActualMarker?>[];
    for (final params in data) {
      result.add(await _buildFeature(params.current.state, params.bitmapIcon));
    }
    return result;
  }

  @override
  void onRemove(List<MarkerEntityInterface<MapLibreActualMarker>> data) {
    for (final entity in data) {
      cancelAnimation(entity.state.id);
      _bitmaps.remove(entity.state.id);
    }
  }

  Future<void> drawDragLayer() async {
    if (!holder.styleLoaded || _disposed) return;
    await dragLayer.drawSelected(map);
  }

  Future<void> redraw() => _drawing.withLock(() async {
    if (!holder.styleLoaded || _disposed) return;
    await _addPendingImages();
    await markerLayer.draw(markerManager.allEntities(), map);
  });

  // 地図が回ったら、各フィーチャーの並び順キー（symbol-sort-key）を付け直して流し直す。
  @override
  Future<void> applyDrawOrder(
    List<MarkerEntityInterface<MapLibreActualMarker>> entities,
  ) async {
    final target = entities.where((entity) => !entity.tiling).toList();
    for (final entity in target) {
      final properties = entity.marker?['properties'];
      if (properties is Map) {
        properties[MapLibreMarkerOverlayRendererProp.Z_INDEX] = drawOrderOf(
          entity.state,
        );
      }
    }
    await _drawing.withLock(() async {
      if (!holder.styleLoaded || _disposed) return;
      await _addPendingImages();
      await markerLayer.draw(target, map);
    });
  }

  @override
  Future<void> onPostProcess() async {
    final target = markerManager
        .allEntities()
        .where((entity) => !entity.tiling)
        .toList();
    if (markerLayer.wouldSkipDraw(target)) return;
    await _drawing.withLock(() async {
      if (!holder.styleLoaded || _disposed) return;
      await _addPendingImages();
      await markerLayer.draw(target, map);
    });
  }

  /// ドラッグ中のマーカーは通常のレイヤ（[markerLayer]）から外して専用の
  /// [dragLayer] へ移す。そうしないと GeoJSON ソースを丸ごと描き直すたびに
  /// 指の位置と食い違う。
  @override
  void onDragSelectionChanged(
    MarkerEntityInterface<MapLibreActualMarker>? previous,
    MarkerEntityInterface<MapLibreActualMarker>? current,
  ) {
    if (current == null) {
      if (previous != null) {
        dragLayer.updatePosition(GeoPoint.from(previous.state.position));
        dragLayer.selected = null;
        unawaited(drawDragLayer());
        markerManager.registerEntity(previous);
        unawaited(redraw());
      }
      return;
    }
    markerManager.removeEntity(current.state.id);
    dragLayer.selected = current;
    dragLayer.updatePosition(GeoPoint.from(current.state.position));
    unawaited(redraw());
    unawaited(drawDragLayer());
  }

  @override
  void onDragPositionChanged(GeoPointInterface position) {
    dragLayer.updatePosition(GeoPoint.from(position));
    unawaited(drawDragLayer());
  }

  @override
  Future<void> onAnimate(
    MarkerEntityInterface<MapLibreActualMarker> entity,
  ) async {
    if (_disposed) return;
    await super.onAnimate(entity);
  }

  void resetStyle() {
    markerLayer.resetStyle();
    dragLayer.resetStyle();
  }

  void dispose() {
    _disposed = true;
    disposeAnimations();
  }
}
