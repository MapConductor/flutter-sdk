part of 'default_marker_icon.dart';

class ImageDefaultIcon extends AbstractDefaultIcon {
  ImageDefaultIcon({
    required Uint8List image,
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
  }) : super(image: image);

  ImageDefaultIcon copy({
    Uint8List? image,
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
    return ImageDefaultIcon(
      image: image ?? this.image!,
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
