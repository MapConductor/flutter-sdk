part of 'custom_icons.dart';

class CircleIcon extends _CustomIcon {
  CircleIcon({
    this.fillColor = const ui.Color(0xffff0000),
    this.strokeColor = _white,
    this.strokeWidth = 1,
    super.scale = 1,
    super.iconSize = 48,
    super.debug = false,
  }) : super(
         anchor: const Offset(0, .5),
         infoAnchor: const Offset(.5, .5),
       );
  final ui.Color fillColor;
  final ui.Color strokeColor;
  final double strokeWidth;

  CircleIcon copy({
    ui.Color? fillColor,
    ui.Color? strokeColor,
    double? strokeWidth,
    double? scale,
    double? iconSize,
  }) => CircleIcon(
    fillColor: fillColor ?? this.fillColor,
    strokeColor: strokeColor ?? this.strokeColor,
    strokeWidth: strokeWidth ?? this.strokeWidth,
    scale: scale ?? this.scale,
    iconSize: iconSize ?? this.iconSize,
    debug: debug,
  );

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
      other is CircleIcon && _properties == other._properties;

  @override
  int get hashCode => _properties.hashCode;

  @override
  String toString() => 'CircleIcon($_properties)';
  static Future<CircleIcon> create({
    ui.Color fillColor = const ui.Color(0xffff0000),
    ui.Color strokeColor = _white,
    double strokeWidth = 1,
    double scale = 1,
    double iconSize = 48,
    bool debug = false,
  }) async {
    final icon = CircleIcon(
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
      (CircleIcon, fillColor, strokeColor, line, s, d, debug),
      () => _render(s, s, d, const Offset(0, .5), (canvas) {
        if (debug) _frame(canvas, s, s);
        final center = ui.Offset(s / 2, s / 2);
        canvas.drawCircle(center, s / 2 - line, ui.Paint()..color = fillColor);
        canvas.drawCircle(
          center,
          s / 2 - line,
          ui.Paint()
            ..style = ui.PaintingStyle.stroke
            ..strokeWidth = line
            ..color = strokeColor,
        );
        if (debug) {
          final cross = ui.Paint()
            ..color = _black
            ..strokeWidth = line;
          canvas.drawLine(ui.Offset(s / 2, 0), ui.Offset(s / 2, s), cross);
          canvas.drawLine(ui.Offset(0, s / 2), ui.Offset(s, s / 2), cross);
        }
      }),
    );
  }
}
