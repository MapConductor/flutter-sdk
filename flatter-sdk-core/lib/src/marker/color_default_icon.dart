part of 'default_marker_icon.dart';

class ColorDefaultIcon extends AbstractDefaultIcon {
  ColorDefaultIcon({
    super.fillColor,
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
  });

  ColorDefaultIcon copy({
    ui.Color? fillColor,
    ui.Color? strokeColor,
    double? strokeWidth,
    double? scale,
    Object? label = _omitted,
    ui.Color? labelTextColor,
    double? labelTextSize,
    String? labelTypeFace,
    ui.Color? labelStrokeColor,
    String? labelPosition,
    String? labelWritingMode,
    Offset? infoAnchor,
    double? iconSize,
    bool? debug,
    double? pixelRatio,
  }) {
    return ColorDefaultIcon(
      fillColor: fillColor ?? this.fillColor,
      strokeColor: strokeColor ?? this.strokeColor,
      strokeWidth: strokeWidth ?? this.strokeWidth,
      scale: scale ?? this.scale,
      label: identical(label, _omitted) ? this.label : label as String?,
      labelTextColor: labelTextColor ?? this.labelTextColor,
      labelTextSize: labelTextSize ?? this.labelTextSize,
      labelTypeFace: labelTypeFace ?? this.labelTypeFace,
      labelStrokeColor: labelStrokeColor ?? this.labelStrokeColor,
      labelPosition: labelPosition ?? this.labelPosition,
      labelWritingMode: labelWritingMode ?? this.labelWritingMode,
      infoAnchor: infoAnchor ?? requestedInfoAnchor,
      iconSize: iconSize ?? this.iconSize,
      debug: debug ?? this.debug,
      pixelRatio: pixelRatio ?? this.pixelRatio,
    );
  }
}

typedef DefaultMarkerIcon = ColorDefaultIcon;
