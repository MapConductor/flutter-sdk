import 'dart:ui' as ui;
import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import 'map_icon_glyph.dart';

class PinGlyphIcon extends AbstractDefaultIcon {
  PinGlyphIcon({
    required this.glyph,
    super.fillColor,
    this.glyphColor = const ui.Color(0xffffffff),
    super.strokeColor,
    super.strokeWidth,
    super.scale,
    super.infoAnchor,
    super.iconSize,
    super.debug,
    super.pixelRatio,
  }) : super(labelStrokeColor: const ui.Color(0));
  final MapIconGlyph glyph;
  final ui.Color glyphColor;
  @override
  Object getUniqueProperties() => (glyph, fillColor, glyphColor);
  @override
  void drawMarkerFill(
    ui.Canvas canvas,
    ui.Path path,
    double canvasSize,
    double iconScale,
  ) {
    super.drawMarkerFill(canvas, path, canvasSize, iconScale);
    final glyphSize = canvasSize * .42;
    canvas.save();
    canvas.translate(
      (canvasSize - glyphSize) / 2,
      canvasSize * .35 - glyphSize / 2,
    );
    canvas.scale(glyphSize / glyph.viewBoxSize);
    canvas.drawPath(glyph.toPath(), ui.Paint()..color = glyphColor);
    canvas.restore();
  }

  PinGlyphIcon copy({
    MapIconGlyph? glyph,
    ui.Color? fillColor,
    ui.Color? glyphColor,
    ui.Color? strokeColor,
    double? strokeWidth,
    double? scale,
    Offset? infoAnchor,
    double? iconSize,
    bool? debug,
    double? pixelRatio,
  }) => PinGlyphIcon(
    glyph: glyph ?? this.glyph,
    fillColor: fillColor ?? this.fillColor,
    glyphColor: glyphColor ?? this.glyphColor,
    strokeColor: strokeColor ?? this.strokeColor,
    strokeWidth: strokeWidth ?? this.strokeWidth,
    scale: scale ?? this.scale,
    infoAnchor: infoAnchor ?? requestedInfoAnchor,
    iconSize: iconSize ?? this.iconSize,
    debug: debug ?? this.debug,
    pixelRatio: pixelRatio ?? this.pixelRatio,
  );
}
