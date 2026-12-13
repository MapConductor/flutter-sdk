import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flatter_sdk_core/flatter_sdk_core.dart';

part 'circle_icon.dart';
part 'flag_icon.dart';
part 'round_info_bubble_icon.dart';
part 'right_tail_info_bubble_icon.dart';

const _bottom = Offset(.5, 1),
    _white = ui.Color(0xffffffff),
    _gray = ui.Color(0xff888888),
    _black = ui.Color(0xff000000);
double get _density =>
    ui.PlatformDispatcher.instance.views.firstOrNull?.devicePixelRatio ?? 1;

Future<BitmapIcon> _render(
  double w,
  double h,
  double density,
  Offset anchor,
  void Function(ui.Canvas) draw,
) async {
  final recorder = ui.PictureRecorder();
  draw(ui.Canvas(recorder));
  final picture = recorder.endRecording();
  final image = await picture.toImage(w.toInt(), h.toInt());
  picture.dispose();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return BitmapIcon(
    bitmap: bytes!.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
    anchor: anchor,
    size: Size(w / density, h / density),
  );
}

void _frame(ui.Canvas canvas, double width, double height) {
  canvas.drawRect(
    ui.Rect.fromLTWH(0, 0, width, height),
    ui.Paint()
      ..color = _black
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 1,
  );
}

abstract class _CustomIcon extends BitmapMarkerIcon
    implements RasterizedMarkerIcon {
  _CustomIcon({
    required Offset anchor,
    required super.infoAnchor,
    required this.iconSize,
    required this.scale,
    required this.debug,
  }) : super(
         BitmapIcon(
           bitmap: transparentTilePng,
           anchor: anchor,
           size: Size(iconSize * scale, iconSize * scale),
         ),
       ) {
    ready = draw().then((value) {
      _result = value;
      return this;
    });
  }
  @override
  final double iconSize, scale;
  @override
  final bool debug;
  BitmapIcon? _result;
  @override
  BitmapIcon get bitmap => _result ?? super.bitmap;
  @override
  Size get extentRatio => Size(bitmap.size.width / (iconSize * scale), bitmap.size.height / (iconSize * scale));
  @override
  late final Future<MarkerIconInterface> ready;
  Future<BitmapIcon> draw();
  @override
  bool whenImageLoaded(void Function() listener) {
    if (_result != null) return false;
    ready.then<void>(
      (_) => listener(),
      onError: (Object _, StackTrace __) {},
    );
    return true;
  }
}

Future<BitmapIcon> _bubble(
  String label,
  String? snippet,
  String? asset,
  ui.Color fill,
  ui.Color color,
  double scale,
  double iconSize,
  bool debug,
) {
  final d = _density, s = (iconSize * scale * d).roundToDouble();
  return BitmapIconCache.getOrCreate(
    (label, snippet, asset, fill, color, s, d, debug),
    () async {
      final right = snippet != null, p = s * .1, m = right ? 2 * p : p;
      TextPainter text(String value, double size, ui.Color c) => TextPainter(
        text: TextSpan(
          text: value,
          style: TextStyle(fontSize: size, color: c),
        ),
        textDirection: ui.TextDirection.ltr,
      )..layout();
      final title = text(label, s * (right ? .7 : .5), color),
          sub = snippet == null ? null : text(snippet, s * .4, _gray);
      final w = s + title.width + (right ? 5 : 4) * p,
          h =
              math.max(s, title.height) +
              (right ? 3 : 2) * p +
              (sub?.height ?? 0),
          tail = h / 8;
      ui.Image? image;
      try {
        if (asset != null) {
          final data = await rootBundle.load(asset);
          final codec = await ui.instantiateImageCodec(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          );
          try {
            image = (await codec.getNextFrame()).image;
          } finally {
            codec.dispose();
          }
        }
        return await _render(w, h + tail, d, _bottom, (canvas) {
          if (debug) _frame(canvas, w, h + tail);
          final rect = ui.Rect.fromLTWH(0, 0, w, h);
          final path = ui.Path();
          if (right) {
            path.addRect(rect);
          } else {
            path.addRRect(
              ui.RRect.fromRectAndRadius(rect, ui.Radius.circular(h / 2)),
            );
          }
          final x = right ? w - w / 6 : w / 2, r = right ? w / 18 : tail;
          path
            ..moveTo(x - r, h)
            ..lineTo(x + r, h)
            ..lineTo(x, h + tail)
            ..close();
          canvas.drawPath(path, ui.Paint()..color = fill);
          final dest = ui.Rect.fromLTRB(
            m.floorToDouble(),
            m.floorToDouble(),
            (p + s).floorToDouble(),
            (p + s).floorToDouble(),
          );
          final img = image;
          if (img != null) {
            canvas.drawImageRect(
              img,
              ui.Rect.fromLTWH(
                0,
                0,
                img.width.toDouble(),
                img.height.toDouble(),
              ),
              dest,
              ui.Paint()..filterQuality = ui.FilterQuality.high,
            );
          } else {
            canvas.save();
            canvas.translate(dest.left, dest.top);
            canvas.scale(dest.width / 24);
            final marker = AbstractDefaultIcon.markerPath()
              ..fillType = ui.PathFillType.evenOdd
              ..addOval(
                ui.Rect.fromCircle(center: const ui.Offset(12, 8), radius: 4),
              );
            canvas.drawPath(
              marker,
              ui.Paint()..color = const ui.Color(0xffff0000),
            );
            canvas.restore();
          }
          title.paint(canvas, ui.Offset(m + s + p, m + (s - title.height) / 2));
          if (sub != null)
            sub.paint(
              canvas,
              ui.Offset(
                m,
                h -
                    m -
                    sub.computeDistanceToActualBaseline(
                      ui.TextBaseline.alphabetic,
                    ),
              ),
            );
        });
      } finally {
        image?.dispose();
        title.dispose();
        sub?.dispose();
      }
    },
  );
}
