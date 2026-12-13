part of 'custom_icons.dart';

class RightTailInfoBubbleIcon extends _CustomIcon {
  RightTailInfoBubbleIcon({
    required this.label,
    required this.snippet,
    required this.asset,
    this.fillColor = _white,
    this.labelTextColor = _black,
    super.scale = 1,
    super.iconSize = 32,
    super.debug = false,
  }) : super(anchor: _bottom, infoAnchor: _bottom);
  final String label;
  final String snippet;
  final String asset;
  final ui.Color fillColor;
  final ui.Color labelTextColor;

  RightTailInfoBubbleIcon copy({
    String? asset,
    String? label,
    String? snippet,
    ui.Color? fillColor,
    double? scale,
    required double iconSize,
  }) => RightTailInfoBubbleIcon(
    label: label ?? this.label,
    snippet: snippet ?? this.snippet,
    asset: asset ?? this.asset,
    fillColor: fillColor ?? this.fillColor,
    labelTextColor: labelTextColor,
    scale: scale ?? this.scale,
    iconSize: iconSize,
    debug: debug,
  );

  Object get _properties => (
    iconDrawable: asset,
    label: label,
    snippet: snippet,
    fillColor: fillColor,
    labelTextColor: labelTextColor,
    scale: scale,
    iconSize: iconSize,
    debug: debug,
  );

  @override
  bool operator ==(Object other) =>
      other is RightTailInfoBubbleIcon && _properties == other._properties;

  @override
  int get hashCode => _properties.hashCode;

  @override
  String toString() => 'RightTailInfoBubbleIcon($_properties)';
  static Future<RightTailInfoBubbleIcon> create({
    required String label,
    required String snippet,
    required String asset,
    ui.Color fillColor = _white,
    ui.Color labelTextColor = _black,
    double scale = 1,
    double iconSize = 32,
    bool debug = false,
  }) async {
    final icon = RightTailInfoBubbleIcon(
      label: label,
      snippet: snippet,
      asset: asset,
      fillColor: fillColor,
      labelTextColor: labelTextColor,
      scale: scale,
      iconSize: iconSize,
      debug: debug,
    );
    await icon.ready;
    return icon;
  }

  @override
  Future<BitmapIcon> draw() {
    return _bubble(
      label,
      snippet,
      asset,
      fillColor,
      labelTextColor,
      scale,
      iconSize,
      debug,
    );
  }
}
