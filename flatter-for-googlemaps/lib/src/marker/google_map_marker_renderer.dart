import 'dart:async';

import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    as gm;

import '../google_map_type_alias.dart';
import '../google_map_view_holder.dart';
import 'bitmap_descriptor_cache.dart';

/// android-sdk の `GoogleMapMarkerRenderer`。
///
/// Each native marker is a plugin [gm.Marker] whose id is the state id
/// (android-sdk's `marker.tag`). Changes go to the map store of the holder,
/// which sends them in one platform call per batch.
class GoogleMapMarkerRenderer
    extends AbstractMarkerOverlayRenderer<GoogleMapActualMarker> {
  GoogleMapMarkerRenderer({required this.holder, this.markerManager});

  @override
  final GoogleMapViewHolder holder;

  /// The markers this renderer draws, for the tap's screen projection (the
  /// main controller's or a strategy group's).
  final MarkerManager<GoogleMapActualMarker>? markerManager;

  GoogleMapObjectStore<gm.Marker> get _store => holder.map.markers;

  /// The bitmap each native marker shows, for the animation overlay.
  final _bitmaps = <String, BitmapIcon>{};
  final _drawn = <String>{};
  bool _disposed = false;

  // zIndex が第 1 キー、同じなら画面で下（北が上なら南、さらに西）が手前。値を小さく保つのは、
  // Google が大きな値（以前の -緯度 × 10^6）を明示の小さな zIndex と正しく比べないため。
  // The plugin's z-index is an int, so the core's integer draw order is used.
  int resolveZIndex(MarkerState state) => drawOrderIntOf(state);

  // 地図が回ったら、今ある全マーカーの zIndex を付け直す。
  @override
  void applyDrawOrder(
    List<MarkerEntityInterface<GoogleMapActualMarker>> entities,
  ) {
    if (_disposed) return;
    for (final entity in entities) {
      final marker = entity.marker;
      if (marker == null) continue;
      final next = marker.copyWith(zIndexIntParam: resolveZIndex(entity.state));
      entity.marker = next;
      _put(next);
    }
  }

  @override
  BitmapIcon? animationIcon(
    MarkerEntityInterface<GoogleMapActualMarker> entity,
  ) => _bitmaps[entity.state.id];

  @override
  Future<Offset> animationScreenOffset(GeoPointInterface target) =>
      holder.toScreenOffsetAsync(target);

  @override
  void setMarkerVisible(
    MarkerEntityInterface<GoogleMapActualMarker> markerEntity,
    bool visible,
  ) {
    final marker = markerEntity.marker;
    if (marker == null || _disposed) return;
    final next = marker.copyWith(visibleParam: visible);
    markerEntity.marker = next;
    _put(next);
  }

  @override
  void setMarkerPosition(
    MarkerEntityInterface<GoogleMapActualMarker> markerEntity,
    GeoPoint position,
  ) {
    final marker = markerEntity.marker;
    if (marker == null || _disposed) return;
    final next = marker.copyWith(positionParam: position.toLatLng());
    markerEntity.marker = next;
    _put(next);
  }

  /// Keeps the stored value at the position the user dragged the native
  /// marker to, so that the next update does not move it back.
  void followDraggedMarker(
    MarkerEntityInterface<GoogleMapActualMarker> markerEntity,
    gm.LatLng position,
  ) {
    final marker = markerEntity.marker;
    if (marker == null || _disposed) return;
    markerEntity.marker = marker.copyWith(positionParam: position);
  }

  gm.Marker _create(MarkerState state, BitmapIcon icon, {bool visible = true}) {
    final entry = animationEntry(state.id);
    if (entry != null &&
        (!identical(entry.state, state) ||
            state.getAnimation() != entry.animation)) {
      cancelAnimation(state.id);
    }
    _bitmaps[state.id] = icon;
    return gm.Marker(
      markerId: gm.MarkerId(state.id),
      position: state.position.toLatLng(),
      anchor: icon.anchor,
      icon: BitmapDescriptorCache.fromBitmap(icon),
      draggable: state.draggable,
      // MapConductor handles the tap (dispatchNativeMarkerClick); without
      // this the SDK would also open an info window and move the camera.
      consumeTapEvents: true,
      visible: visible,
      zIndexInt: resolveZIndex(state),
    );
  }

  void _put(gm.Marker marker) {
    _drawn.add(marker.markerId.value);
    _store.put(marker);
  }

  @override
  List<GoogleMapActualMarker?> onAdd(
    List<MarkerOverlayRendererInterfaceAddParamsInterface> data,
  ) {
    if (_disposed) return List.filled(data.length, null);
    return [
      for (final params in data)
        () {
          final marker = _create(params.state, params.bitmapIcon);
          _put(marker);
          return marker;
        }(),
    ];
  }

  @override
  void onRemove(List<MarkerEntityInterface<GoogleMapActualMarker>> data) {
    for (final entity in data) {
      cancelAnimation(entity.state.id);
      _bitmaps.remove(entity.state.id);
      final marker = entity.marker;
      if (marker != null && _drawn.remove(marker.markerId.value)) {
        _store.remove(marker.markerId);
      }
    }
  }

  @override
  Future<void> onPostProcess() => _store.flush();

  @override
  List<GoogleMapActualMarker?> onChange(
    List<
      MarkerOverlayRendererInterfaceChangeParamsInterface<GoogleMapActualMarker>
    >
    data,
  ) {
    if (_disposed) return List.filled(data.length, null);
    return [
      for (final params in data)
        () {
          final prev = params.prev.marker;
          final state = params.current.state;
          final next = prev == null
              ? _create(
                  state,
                  params.bitmapIcon,
                  visible: params.current.visible,
                )
              : prev.copyWith(
                  iconParam:
                      params.prev.fingerPrint.icon !=
                          params.current.fingerPrint.icon
                      ? BitmapDescriptorCache.fromBitmap(params.bitmapIcon)
                      : null,
                  anchorParam: params.bitmapIcon.anchor,
                  positionParam: state.position.toLatLng(),
                  draggableParam: state.draggable,
                  visibleParam: params.current.visible,
                  zIndexIntParam: resolveZIndex(state),
                );
          if (prev != null) _bitmaps[state.id] = params.bitmapIcon;
          // Google Mapsはマーカーを再作成しなくてよいので、同じ id のマーカーを返す
          _put(next);
          return next;
        }(),
    ];
  }

  /// Takes every marker this renderer drew off the map (a strategy group
  /// leaving the map).
  void removeAll() {
    for (final id in _drawn) {
      _store.remove(gm.MarkerId(id));
    }
    _drawn.clear();
  }

  void dispose() {
    _disposed = true;
    disposeAnimations();
  }
}
