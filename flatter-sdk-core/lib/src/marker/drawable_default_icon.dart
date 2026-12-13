part of 'default_marker_icon.dart';

class DrawableDefaultIcon extends AbstractDefaultIcon {
  DrawableDefaultIcon({
    required String asset,
    super.strokeColor,
    super.strokeWidth,
    super.scale,
    super.label,
    super.labelTextColor,
    super.labelTextSize,
    super.labelTypeFace,
    super.labelStrokeColor,
    super.labelPosition,
    super.labelWritingMode,
    super.infoAnchor,
    super.iconSize,
    super.debug,
    super.pixelRatio,
  }) : super(asset: asset);

  /// The drawable is identified by its asset name.
  @override
  Object getUniqueProperties() => asset!;

  DrawableDefaultIcon copy({
    String? asset,
    ui.Color? strokeColor,
    double? strokeWidth,
    double? scale,
    Object? label = _omitted,
    ui.Color? labelTextColor,
    double? labelTextSize,
    String? labelTypeFace,
    ui.Color? labelStrokeColor,
    String? labelPosition,
    double? iconSize,
    bool? debug,
    double? pixelRatio,
  }) {
    return DrawableDefaultIcon(
      asset: asset ?? this.asset!,
      strokeColor: strokeColor ?? this.strokeColor,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      scale: scale ?? this.scale,
      label: identical(label, _omitted) ? this.label : label as String?,
      labelTextColor: labelTextColor ?? this.labelTextColor,
      labelTextSize: labelTextSize ?? this.labelTextSize,
      labelTypeFace: labelTypeFace ?? this.labelTypeFace,
      labelStrokeColor: labelStrokeColor ?? this.labelStrokeColor,
      labelPosition: labelPosition ?? this.labelPosition,
      labelWritingMode: labelWritingMode,
      infoAnchor: requestedInfoAnchor,
      iconSize: iconSize ?? this.iconSize,
      debug: debug ?? this.debug,
      pixelRatio: pixelRatio ?? this.pixelRatio,
    );
  }
}
