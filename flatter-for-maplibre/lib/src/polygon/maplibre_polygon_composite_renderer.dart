part of '../maplibre_shape_overlay_renderer.dart';

/// 塗りと輪郭を 1 つのレンダラとして PolygonController に渡すための合成レンダラ。
///
/// fill レイヤーは幅 1 px の輪郭しか描けないので、輪郭は別のポリライン
/// （`outline-<id>`）として [outline] で描く。塗りのエンティティはコントローラと同じ
/// [fill] の polygonManager に、輪郭は [outline] の polylineManager に載る。
class MapLibrePolygonCompositeRenderer
    extends PolygonOverlayRendererInterface<MapLibreActualPolygon> {
  MapLibrePolygonCompositeRenderer({required this.fill, required this.outline});

  final MapLibrePolygonOverlayRenderer fill;
  final MapLibrePolylineOverlayRenderer outline;

  @override
  List<MapLibreActualPolygon?> onAdd(
    List<OverlayAddParams<PolygonState>> data,
  ) {
    final polygons = fill.onAdd(data);
    for (var i = 0; i < data.length; i++) {
      if (polygons[i] != null) _putOutline(data[i].state);
    }
    return polygons;
  }

  @override
  List<MapLibreActualPolygon?> onChange(
    List<OverlayRendererInterfaceChangeParamsInterface<PolygonEntityInterface<MapLibreActualPolygon>>>
    data,
  ) {
    final polygons = fill.onChange(data);
    for (var i = 0; i < data.length; i++) {
      if (polygons[i] != null) _putOutline(data[i].current.state);
    }
    return polygons;
  }

  @override
  Future<void> onRemove(
    List<PolygonEntityInterface<MapLibreActualPolygon>> data,
  ) async {
    for (final entity in data) {
      outline.polylineManager.removeEntity(_outlineId(entity.state.id));
    }
    await fill.onRemove(data);
    await outline.onPostProcess();
  }

  @override
  Future<void> onPostProcess() async {
    await fill.onPostProcess();
    await outline.onPostProcess();
  }

  void _putOutline(PolygonState state) {
    final outlineState = toOutlineState(state);
    if (outlineState == null) return;
    final polyline = outline.createPolyline(outlineState);
    if (polyline != null) {
      outline.polylineManager.registerEntity(
        PolylineEntity(polyline: polyline, state: outlineState),
      );
    }
  }

  /// 外周だけを閉じたポリラインにする（穴の輪郭は描かない）。
  static PolylineState? toOutlineState(PolygonState state) {
    final points = state.points;
    if (points.isEmpty) return null;
    return PolylineState(
      points: closeRing(points),
      id: _outlineId(state.id),
      strokeColor: state.strokeColor,
      strokeWidth: state.strokeWidth,
      geodesic: state.geodesic,
      zIndex: state.zIndex,
      extra: state.extra,
    );
  }
}

String _outlineId(String polygonId) => 'outline-$polygonId';
