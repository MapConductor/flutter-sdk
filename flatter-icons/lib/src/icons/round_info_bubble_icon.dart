part of 'custom_icons.dart';

class RoundInfoBubbleIcon extends _CustomIcon {
  RoundInfoBubbleIcon({
    required this.label,
    this.fillColor = _white,
    super.scale = 1,
    super.iconSize = 32,
    this.asset,
    super.debug = false,
  }) : super(anchor: _bottom, infoAnchor: _bottom);
  final String label;
  final ui.Color fillColor;
  final String? asset;

  RoundInfoBubbleIcon copy({
    String? asset,
    String? label,
    ui.Color? fillColor,
    double? scale,
    required double iconSize,
  }) => RoundInfoBubbleIcon(
    label: label ?? this.label,
    fillColor: fillColor ?? this.fillColor,
    scale: scale ?? this.scale,
    iconSize: iconSize,
    asset: asset ?? this.asset,
    debug: debug,
  );

  Object get _properties => (
    iconDrawable: asset,
    label: label,
    fillColor: fillColor,
    scale: scale,
    iconSize: iconSize,
    debug: debug,
  );

  @override
  bool operator ==(Object other) =>
      other is RoundInfoBubbleIcon && _properties == other._properties;

  @override
  int get hashCode => _properties.hashCode;

  @override
  String toString() => 'RoundInfoBubbleIcon($_properties)';
  static Future<RoundInfoBubbleIcon> create({
    required String label,
    ui.Color fillColor = _white,
    double scale = 1,
    double iconSize = 32,
    String? asset,
    bool debug = false,
  }) async {
    final icon = RoundInfoBubbleIcon(
      label: label,
      fillColor: fillColor,
      scale: scale,
      iconSize: iconSize,
      asset: asset,
      debug: debug,
    );
    await icon.ready;
    return icon;
  }

  @override
  Future<BitmapIcon> draw() {
    return _bubble(
      label,
      null,
      asset,
      fillColor,
      _black,
      scale,
      iconSize,
      debug,
    );
  }
}
