import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show Offset, Size;

import 'package:flutter/widgets.dart' show TextPainter, TextSpan, TextStyle, StringCharacters;
import '../internal_map_conductor_api.dart';
import 'marker.dart';
import 'marker_icon.dart';

/// A typeset label, supplied by a platform font renderer. The offsets are
/// relative to the marker anchor, in the icon bitmap's logical pixels.
class MarkerTileLabel {
  const MarkerTileLabel(this.bitmap,
      {required this.centerOffsetX, required this.centerOffsetY});

  final BitmapIcon bitmap;
  final double centerOffsetX;
  final double centerOffsetY;
}

/// An icon that supplies its body and label separately for the back-to-front
/// body pass followed by the label pass.
abstract interface class MarkerTileIconParts implements MarkerIconInterface {
  ({BitmapIcon body, MarkerTileLabel? label}) tileParts();
}

/// Flutter BitmapIcon sizes are logical pixels. The tile renderer applies
/// the request's scale and pixel ratio after measuring this extent.
@InternalMapConductorApi()
abstract final class LabelledIconExtent {
  static double _maxPx = 0;
  static double get maxPx => _maxPx;
  static void note(
      {required double width,
      required double height,
      required double anchorX,
      required double anchorY}) {
    final extent = math.max(width * math.max(anchorX, 1 - anchorX),
        height * math.max(anchorY, 1 - anchorY));
    if (extent.isFinite && extent > _maxPx) _maxPx = extent;
  }
}

/// Dimensions in bitmap pixels. Content width excludes the outline.
class LabelMetrics {
  const LabelMetrics(
      {required this.width, required this.height, required this.contentWidth});
  final double width, height, contentWidth;
}

class IconLabelLayout {
  const IconLabelLayout._(
      this.markerSize,
      this.bitmapWidth,
      this.bitmapHeight,
      this.markerOffsetX,
      this.markerOffsetY,
      this.labelCenterX,
      this.labelCenterY);
  final int markerSize, bitmapWidth, bitmapHeight;
  final double markerOffsetX, markerOffsetY, labelCenterX, labelCenterY;
  static const defaultLabelPosition = 'center center';
  static const defaultLabelWritingMode = 'horizontal-tb';
  static (int, int) parseLabelPosition(String position) {
    int h = 0, v = 0;
    for (final word in position.trim().toLowerCase().split(RegExp(r'\s+'))) {
      switch (word) {
        case 'left':
          h = -1;
        case 'right':
          h = 1;
        case 'top':
          v = -1;
        case 'bottom':
          v = 1;
      }
    }
    return (h, v);
  }

  static bool isVertical(String mode) =>
      const {'vertical-rl', 'vertical-lr'}.contains(mode.trim().toLowerCase());
  Offset toBitmapFraction(Offset requested) => Offset((markerOffsetX + requested.dx * markerSize) / bitmapWidth, (markerOffsetY + requested.dy * markerSize) / bitmapHeight);
  Size get extentRatio => Size(bitmapWidth / markerSize, bitmapHeight / markerSize);
  static IconLabelLayout compute(
      {required int markerSize,
      required double bodyLeft,
      required double bodyRight,
      required double bodyTop,
      required double bodyBottom,
      required double centerY,
      required double sideCenterY,
      required LabelMetrics? label,
      required double outlinePx,
      String labelPosition = defaultLabelPosition}) {
    if (markerSize <= 0) throw ArgumentError.value(markerSize, 'markerSize');
    final size = markerSize.toDouble();
    if (label == null)
      return IconLabelLayout._(
          markerSize, markerSize, markerSize, 0, 0, size / 2, centerY);
    final padding = size * .1;
    final (h, v) = parseLabelPosition(labelPosition);
    final gap = math.max(outlinePx, size * .05);
    final cx = h < 0
        ? bodyLeft - gap - label.width / 2
        : h > 0
            ? bodyRight + gap + label.width / 2
            : size / 2;
    final cy = h != 0
        ? (v < 0
            ? bodyTop + label.height / 2
            : v > 0
                ? bodyBottom - label.height / 2
                : sideCenterY)
        : (v < 0
            ? bodyTop - gap - label.height / 2
            : v > 0
                ? bodyBottom + gap + label.height / 2
                : centerY);
    final int w;
    final double dx;
    if (h == 0) {
      w = math.max(size, label.contentWidth + padding).toInt();
      dx = (w - markerSize) / 2;
    } else {
      final left = math.min(0.0, cx - label.width / 2 - padding / 2),
          right = math.max(size, cx + label.width / 2 + padding / 2);
      w = (right - left).ceil();
      dx = -left;
    }
    final dy = (-math.min(0.0, cy - label.height / 2)).ceilToDouble();
    final height = dy.toInt() + math.max(size, cy + label.height / 2).ceil();
    return IconLabelLayout._(markerSize, w, height, dx, dy, dx + cx, dy + cy);
  }
}

/// Layout shared by composed marker images and separately rendered tile labels.
/// Only grapheme segmentation, font metrics and painting require a host.
@InternalMapConductorApi()
abstract class LabelTypesetterBase<C, P> {
  const LabelTypesetterBase(
      {required this.text,
      required this.textSizePx,
      required this.outlinePx,
      required this.vertical});
  static const HORIZONTAL = 'horizontal-tb';
  static bool isVertical(String writingMode) =>
      IconLabelLayout.isVertical(writingMode);
  final String text;
  final double textSizePx, outlinePx;
  final bool vertical;
  Iterable<String> get glyphs;
  P createPainter(String glyph, bool outline);
  double widthOf(P painter);
  double heightOf(P painter);
  void paint(P painter, C canvas, double x, double y);
  void disposePainter(P painter);

  LabelMetrics measure() {
    double width = 0, height = 0;
    for (final glyph in glyphs) {
      final p = createPainter(glyph, false);
      try {
        width = math.max(width, widthOf(p));
        height += vertical ? textSizePx : heightOf(p);
      } finally {
        disposePainter(p);
      }
    }
    if (vertical) width = math.max(width, textSizePx).ceilToDouble();
    return LabelMetrics(
      width: width + 2 * outlinePx,
      height: height + 2 * outlinePx,
      contentWidth: width,
    );
  }

  void draw(
    C canvas,
    double centerX,
    double centerY, {
    bool alignToPixel = false,
  }) {
    double align(double v) => alignToPixel ? v.roundToDouble() : v;
    final start = align(centerY - glyphs.length * textSizePx / 2);
    for (final (i, glyph) in glyphs.indexed) {
      for (final outline in [true, false]) {
        final p = createPainter(glyph, outline);
        try {
          final x = vertical
              ? align(centerX) - widthOf(p) / 2
              : align(centerX - widthOf(p) / 2);
          final y = vertical
              ? start + (i + .5) * textSizePx - heightOf(p) / 2
              : align(centerY - heightOf(p) / 2);
          paint(p, canvas, x, y);
        } finally {
          disposePainter(p);
        }
      }
    }
  }
}

/// Typesets marker labels with Flutter text layout.
@InternalMapConductorApi()
class LabelTypesetter extends LabelTypesetterBase<ui.Canvas, TextPainter> {
  LabelTypesetter({
    required super.text,
    required super.textSizePx,
    required super.outlinePx,
    required super.vertical,
    required this.typeface,
    required this.color,
    required this.stroke,
  });
  final String? typeface;
  final ui.Color color, stroke;

  @override
  Iterable<String> get glyphs => vertical ? text.characters : [text];
  @override
  double widthOf(TextPainter p) => p.width;
  @override
  double heightOf(TextPainter p) => p.height;
  @override
  void paint(TextPainter p, ui.Canvas canvas, double x, double y) =>
      p.paint(canvas, ui.Offset(x, y));
  @override
  void disposePainter(TextPainter p) => p.dispose();

  @override
  TextPainter createPainter(String glyph, bool outline) {
    final paint = ui.Paint()..color = outline ? stroke : color;
    if (outline) {
      paint
        ..style = ui.PaintingStyle.stroke
        ..strokeWidth = outlinePx
        ..strokeCap = ui.StrokeCap.round
        ..strokeJoin = ui.StrokeJoin.round;
    }
    return TextPainter(
      text: TextSpan(
        text: glyph,
        style: TextStyle(
          fontFamily: typeface,
          fontSize: textSizePx,
          foreground: paint,
          fontFeatures: vertical ? const [ui.FontFeature.enable('vert')] : null,
        ),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
  }
}
