import 'dart:typed_data';

import 'overlay_kind.dart';

abstract final class OverlayStacking {
  static const BOTTOM_TO_TOP = [
    OverlayKind.RasterLayer,
    OverlayKind.GroundImage,
    OverlayKind.Polygon,
    OverlayKind.Circle,
    OverlayKind.Polyline,
    OverlayKind.Marker,
  ];
  static const BAND_WIDTH = 1000.0;
  static const _squashScale = 100000.0;

  static int band(OverlayKind kind) => BOTTOM_TO_TOP.indexOf(kind);

  static double flatZIndex(OverlayKind kind, int zIndex) {
    final z = zIndex.toDouble();
    final squashed = z / (z.abs() + _squashScale) * (BAND_WIDTH / 2) * 0.999;
    return (ByteData(4)..setFloat32(0, band(kind) * BAND_WIDTH + squashed))
        .getFloat32(0);
  }

  static L? insertBefore<L>(List<L> layersBottomToTop, OverlayStackingKey key,
      OverlayStackingKey? Function(L) keyOf) {
    for (final layer in layersBottomToTop) {
      final current = keyOf(layer);
      if (current != null && current.compareTo(key) > 0) return layer;
    }
    return null;
  }
}

class OverlayStackingKey implements Comparable<OverlayStackingKey> {
  const OverlayStackingKey({required this.kind, this.zIndex = 0});
  final OverlayKind kind;
  final int zIndex;

  @override
  int compareTo(OverlayStackingKey other) {
    final band =
        OverlayStacking.band(kind).compareTo(OverlayStacking.band(other.kind));
    return band != 0 ? band : zIndex.compareTo(other.zIndex);
  }

  @override
  bool operator ==(Object other) =>
      other is OverlayStackingKey &&
      kind == other.kind &&
      zIndex == other.zIndex;

  @override
  int get hashCode => Object.hash(kind, zIndex);
}

class OverlayLayerStack {
  final _keys = <String, OverlayStackingKey>{};

  void put(String layerId, OverlayStackingKey key) => _keys[layerId] = key;
  void remove(String layerId) => _keys.remove(layerId);
  OverlayStackingKey? keyOf(String layerId) => _keys[layerId];
  String? beforeId(List<String> layerIdsBottomToTop, OverlayStackingKey key) =>
      OverlayStacking.insertBefore(layerIdsBottomToTop, key, keyOf);
}
