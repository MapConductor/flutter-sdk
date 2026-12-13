part of 'default_marker_icon.dart';

class ImageIcon extends AbstractDefaultIcon
    with AndroidDrawableIcon {
  @override
  Future<BitmapIcon> _renderBody(ui.Image? source) =>
      toBitmap(source, size, size, anchor: requestedAnchor);

  @override
  void drawDrawable(
    ui.Canvas canvas,
    ui.Image drawable,
    int width,
    int height,
  ) {
    canvas.drawImageRect(
      drawable,
      ui.Rect.fromLTWH(
        0,
        0,
        drawable.width.toDouble(),
        drawable.height.toDouble(),
      ),
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      ui.Paint()..filterQuality = ui.FilterQuality.high,
    );
  }

  ImageIcon({
    super.image,
    super.imageUrl,
    super.asset,
    super.scale,
    super.label,
    super.labelTextColor,
    super.labelTextSize,
    super.labelTypeFace,
    super.labelStrokeColor,
    super.labelPosition,
    super.labelWritingMode,
    Offset anchor = _center,
    Offset infoAnchor = _center,
    super.iconSize,
    super.debug,
    super.pixelRatio,
  }) : super(square: true, anchor: anchor, infoAnchor: infoAnchor);

  /// The image source and whether a URL image has arrived.
  Object _drawableIdentity() => (
    asset,
    image == null ? null : _contentHash(image!),
    imageUrl,
    _remote != null,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other.runtimeType != runtimeType) return false;
    other as ImageIcon;
    return _drawableIdentity() == other._drawableIdentity() &&
        iconSize == other.iconSize &&
        scale == other.scale &&
        requestedAnchor == other.requestedAnchor &&
        requestedInfoAnchor == other.requestedInfoAnchor &&
        debug == other.debug &&
        label == other.label &&
        labelTextColor == other.labelTextColor &&
        labelTextSize == other.labelTextSize &&
        labelTypeFace == other.labelTypeFace &&
        labelStrokeColor == other.labelStrokeColor &&
        labelPosition == other.labelPosition &&
        labelWritingMode == other.labelWritingMode &&
        pixelRatio == other.pixelRatio;
  }

  /// The appearance without the label: the body image is shared across
  /// labels.
  int _bodyHashCode() => Object.hash(
    _drawableIdentity(),
    iconSize,
    scale,
    requestedAnchor,
    requestedInfoAnchor,
    debug,
  );

  @override
  int get hashCode => Object.hash(
    _bodyHashCode(),
    label,
    labelTextColor,
    labelTextSize,
    labelTypeFace,
    labelStrokeColor,
    labelPosition,
    labelWritingMode,
    pixelRatio,
  );

  ImageIcon copy({
    Uint8List? image,
    String? imageUrl,
    String? asset,
    double? iconSize,
    double? scale,
    Offset? anchor,
    Offset? infoAnchor,
    bool? debug,
    Object? label = _omitted,
    ui.Color? labelTextColor,
    double? labelTextSize,
    String? labelTypeFace,
    ui.Color? labelStrokeColor,
    String? labelPosition,
    String? labelWritingMode,
    double? pixelRatio,
  }) {
    final replaceSource = image != null || asset != null || imageUrl != null;
    return ImageIcon(
      image: image ?? (replaceSource ? null : this.image),
      imageUrl: imageUrl ?? (replaceSource ? null : this.imageUrl),
      asset: asset ?? (replaceSource ? null : this.asset),
      scale: scale ?? this.scale,
      label: identical(label, _omitted) ? this.label : label as String?,
      labelTextColor: labelTextColor ?? this.labelTextColor,
      labelTextSize: labelTextSize ?? this.labelTextSize,
      labelTypeFace: labelTypeFace ?? this.labelTypeFace,
      labelStrokeColor: labelStrokeColor ?? this.labelStrokeColor,
      labelPosition: labelPosition ?? this.labelPosition,
      labelWritingMode: labelWritingMode ?? this.labelWritingMode,
      anchor: anchor ?? requestedAnchor,
      infoAnchor: infoAnchor ?? requestedInfoAnchor,
      iconSize: iconSize ?? this.iconSize,
      debug: debug ?? this.debug,
      pixelRatio: pixelRatio ?? this.pixelRatio,
    );
  }
}
