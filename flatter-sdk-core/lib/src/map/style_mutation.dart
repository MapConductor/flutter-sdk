import 'dart:convert';

sealed class StyleMutation {
  const StyleMutation(this.layerId);

  const factory StyleMutation.SetPaint(
      String layerId, String key, String value, String previous) = SetPaint;
  const factory StyleMutation.SetLayout(
      String layerId, String key, String value, String previous) = SetLayout;
  const factory StyleMutation.SetFilter(
      String layerId, String value, String previous) = SetFilter;
  const factory StyleMutation.SetZoomRange(
      String layerId,
      double? minZoom,
      double? maxZoom,
      double? previousMinZoom,
      double? previousMaxZoom) = SetZoomRange;
  const factory StyleMutation.AddLayer(
      String layerId, String layer, String? beforeId) = AddLayer;
  const factory StyleMutation.RemoveLayer(String layerId) = RemoveLayer;

  final String layerId;
  String get target;
  String get propertyName => 'layer';
  StyleMutation? reversed();
  Object? get _values;

  @override
  bool operator ==(Object other) =>
      other is StyleMutation &&
      runtimeType == other.runtimeType &&
      target == other.target &&
      _values == other._values;

  @override
  int get hashCode => Object.hash(runtimeType, target, _values);

  static List<StyleMutation> parseList(String json) {
    final Object? value;
    try {
      value = jsonDecode(json);
    } on FormatException {
      return [];
    }
    if (value is! List) return [];
    return value
        .whereType<Map<String, dynamic>>()
        .map(_parse)
        .whereType<StyleMutation>()
        .toList();
  }

  static StyleMutation? _parse(Map<String, dynamic> entry) {
    final layerId = entry['layerId']?.toString() ?? '';
    if (layerId.isEmpty) return null;
    return switch (entry['op']) {
      'setPaint' => SetPaint(layerId, entry['key']?.toString() ?? '',
          jsonTextOf(entry['value']), jsonTextOf(entry['previous'])),
      'setLayout' => SetLayout(layerId, entry['key']?.toString() ?? '',
          jsonTextOf(entry['value']), jsonTextOf(entry['previous'])),
      'setFilter' => SetFilter(
          layerId, jsonTextOf(entry['value']), jsonTextOf(entry['previous'])),
      'setZoomRange' => SetZoomRange(
          layerId,
          _readZoom(entry['minZoom']),
          _readZoom(entry['maxZoom']),
          _readZoom(entry['previousMinZoom']),
          _readZoom(entry['previousMaxZoom'])),
      'addLayer' when entry['layer'] is Map => AddLayer(
          layerId, jsonTextOf(entry['layer']), _nonEmpty(entry['beforeId'])),
      'removeLayer' => RemoveLayer(layerId),
      _ => null,
    };
  }

  static String? _nonEmpty(Object? value) {
    final text = value?.toString();
    return text == null || text.isEmpty ? null : text;
  }

  static double? _readZoom(Object? value) {
    final number = value is num
        ? value.toDouble()
        : double.tryParse(value?.toString() ?? '');
    return number == null || number.isNaN ? null : number;
  }

  static String jsonTextOf(Object? value) => switch (value) {
        null || String() || bool() || List() || Map() => jsonEncode(value),
        num() => value.toString(),
        _ => jsonEncode(value.toString()),
      };
}

final class SetPaint extends StyleMutation {
  const SetPaint(super.layerId, this.key, this.value, this.previous);
  final String key;
  final String value;
  final String previous;
  @override
  String get target => 'paint|$layerId|$key';
  @override
  String get propertyName => key;
  @override
  SetPaint reversed() => SetPaint(layerId, key, previous, value);
  @override
  Object get _values => (layerId, key, value, previous);
}

final class SetLayout extends StyleMutation {
  const SetLayout(super.layerId, this.key, this.value, this.previous);
  final String key;
  final String value;
  final String previous;
  @override
  String get target => 'layout|$layerId|$key';
  @override
  String get propertyName => key;
  @override
  SetLayout reversed() => SetLayout(layerId, key, previous, value);
  @override
  Object get _values => (layerId, key, value, previous);
}

final class SetFilter extends StyleMutation {
  const SetFilter(super.layerId, this.value, this.previous);
  final String value;
  final String previous;
  @override
  String get target => 'filter|$layerId';
  @override
  String get propertyName => 'filter';
  @override
  SetFilter reversed() => SetFilter(layerId, previous, value);
  @override
  Object get _values => (value, previous);
}

final class SetZoomRange extends StyleMutation {
  const SetZoomRange(super.layerId, this.minZoom, this.maxZoom,
      this.previousMinZoom, this.previousMaxZoom);
  final double? minZoom;
  final double? maxZoom;
  final double? previousMinZoom;
  final double? previousMaxZoom;
  @override
  String get target => 'zoom|$layerId';
  @override
  String get propertyName => 'zoom range';
  @override
  SetZoomRange reversed() =>
      SetZoomRange(layerId, previousMinZoom, previousMaxZoom, minZoom, maxZoom);
  @override
  Object get _values => (minZoom, maxZoom, previousMinZoom, previousMaxZoom);
}

final class AddLayer extends StyleMutation {
  const AddLayer(super.layerId, this.layer, this.beforeId);
  final String layer;
  final String? beforeId;
  @override
  String get target => 'add|$layerId';
  @override
  RemoveLayer reversed() => RemoveLayer(layerId);
  @override
  Object get _values => (layer, beforeId);
}

final class RemoveLayer extends StyleMutation {
  const RemoveLayer(super.layerId);
  @override
  String get target => 'add|$layerId';
  @override
  StyleMutation? reversed() => null;
  @override
  Object? get _values => null;
}
