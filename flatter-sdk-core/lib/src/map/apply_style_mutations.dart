import 'dart:typed_data';

import 'style_mutation.dart';

abstract class StyleMutationTarget {
  bool get isReady => true;
  bool hasLayer(String layerId);
  void setPaint(String layerId, String key, String valueJson);
  void setLayout(String layerId, String key, String valueJson);
  void setFilter(String layerId, String filterJson);
  void setZoomRange(String layerId, double minZoom, double maxZoom);
  void addLayer(String layerId, String layerJson, String? beforeId);
  void removeLayer(String layerId);
}

List<StyleMutation> applyStyleMutations(
    StyleMutationTarget target, List<StyleMutation> mutations) {
  if (!target.isReady) return [];
  final rejected = <StyleMutation>[];
  for (final mutation in mutations) {
    try {
      if (!_applyOne(target, mutation)) rejected.add(mutation);
    } catch (_) {
      rejected.add(mutation);
    }
  }
  return rejected;
}

bool _applyOne(StyleMutationTarget target, StyleMutation mutation) {
  final id = mutation.layerId;
  if (mutation is! AddLayer &&
      mutation is! RemoveLayer &&
      !target.hasLayer(id)) {
    return false;
  }
  switch (mutation) {
    case SetPaint(:final key, :final value):
      target.setPaint(id, key, value);
    case SetLayout(:final key, :final value):
      target.setLayout(id, key, value);
    case SetFilter(:final value):
      target.setFilter(id, value);
    case SetZoomRange(:final minZoom, :final maxZoom):
      final range = Float32List.fromList([minZoom ?? 0, maxZoom ?? 24]);
      target.setZoomRange(id, range.first, range.last);
    case AddLayer(:final layer, :final beforeId):
      target.addLayer(id, layer, beforeId);
    case RemoveLayer():
      target.removeLayer(id);
  }
  return true;
}
