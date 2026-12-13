part of 'custom_icons.dart';

class FlagIcon extends _CustomIcon {
  FlagIcon({
    this.fillColor = const ui.Color(0xffff0000),
    this.strokeColor = _white,
    this.strokeWidth = 1,
    super.scale = 1,
    super.iconSize = 48,
    super.debug = false,
  }) : super(
         anchor: const Offset(.176, .91),
         infoAnchor: const Offset(.5, 0),
       );
  final ui.Color fillColor;
  final ui.Color strokeColor;
  final double strokeWidth;

  FlagIcon copy({
    ui.Color? fillColor,
    ui.Color? strokeColor,
    double? strokeWidth,
    double? scale,
    double? iconSize,
    bool? debug,
  }) => FlagIcon(
    fillColor: fillColor ?? this.fillColor,
    strokeColor: strokeColor ?? this.strokeColor,
    strokeWidth: strokeWidth ?? this.strokeWidth,
    scale: scale ?? this.scale,
    iconSize: iconSize ?? this.iconSize,
    debug: debug ?? this.debug,
  );
  static Future<FlagIcon> create({
    ui.Color fillColor = const ui.Color(0xffff0000),
    ui.Color strokeColor = _white,
    double strokeWidth = 1,
    double scale = 1,
    double iconSize = 48,
    bool debug = false,
  }) async {
    final icon = FlagIcon(
      fillColor: fillColor,
      strokeColor: strokeColor,
      strokeWidth: strokeWidth,
      scale: scale,
      iconSize: iconSize,
      debug: debug,
    );
    await icon.ready;
    return icon;
  }

  @override
  Future<BitmapIcon> draw() {
    final d = _density,
        s = (iconSize * scale * d).roundToDouble(),
        line = (strokeWidth * d).roundToDouble();
    return BitmapIconCache.getOrCreate(
      (FlagIcon, fillColor, strokeColor, line, s, d, debug),
      () => _render(s, s, d, const Offset(.176, .91), (canvas) {
        if (debug) _frame(canvas, s, s);
        drawFlagOnCanvas(
          canvas,
          ui.Paint()..color = fillColor,
          ui.Paint()
            ..style = ui.PaintingStyle.stroke
            ..strokeWidth = line
            ..color = strokeColor,
          s,
          s,
        );
      }),
    );
  }

  Object get _properties => (
    fillColor: fillColor,
    strokeColor: strokeColor,
    strokeWidth: strokeWidth,
    scale: scale,
    iconSize: iconSize,
    debug: debug,
  );

  @override
  bool operator ==(Object other) =>
      other is FlagIcon && _properties == other._properties;

  @override
  int get hashCode => _properties.hashCode;

  @override
  String toString() => 'FlagIcon($_properties)';

  void drawFlagOnCanvas(
    ui.Canvas canvas,
    ui.Paint fillPaint,
    ui.Paint strokePaint,
    double width,
    double height,
  ) {
    final ratio = height / (51.48 - 5.161);
    canvas.save();
    canvas.translate((width - (45.931 - 5.161) * ratio) / 2, 0);
    canvas.scale(ratio);
    canvas.translate(-5.161, -5.161);
    final flag = ui.Path()
      ..moveTo(14.16, 7.037)
      ..lineTo(41.892, 7.037)
      ..lineTo(42.815, 9.797)
      ..cubicTo(43.339, 10.554, 43.34, 11.517, 42.815, 12.297)
      ..lineTo(41.5, 12.199)
      ..cubicTo(39.579, 16.477, 39.558, 22.846, 41.453, 26.646)
      ..lineTo(42.845, 29.2)
      ..cubicTo(43.295, 29.865, 43.386, 30.384, 43.28, 30.584)
      ..lineTo(41.891, 30.999)
      ..lineTo(14.16, 30.999)
      ..close();
    final pole = ui.Path()
      ..addRect(const ui.Rect.fromLTRB(7.161, 5.5, 12.16, 45.98));
    final cap = ui.Path()
      ..addOval(
        ui.Rect.fromCircle(center: const ui.Offset(9.66, 5.5), radius: 2),
      );
    for (final path in [flag, pole, cap]) {
      canvas.drawPath(path, fillPaint);
      canvas.drawPath(path, strokePaint);
    }
    canvas.restore();
  }
}
