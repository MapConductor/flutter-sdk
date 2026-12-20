import 'dart:math' as math;
import 'package:flutter/widgets.dart';

/// Flutter counterpart of Compose DrawInfoBubble. The bottom-center tip is
/// the attachment point. Padding absorbs taps, while the tail passes them on.
class InfoBubble extends StatelessWidget {
  const InfoBubble({
    super.key,
    required this.child,
    this.bubbleColor = const Color(0xffffffff),
    this.borderColor = const Color(0xff000000),
    this.borderWidth = 2,
    this.contentPadding = 8,
    this.cornerRadius = 4,
    this.tailSize = 8,
    this.onTap,
  }) : assert(
         borderWidth >= 0 &&
             contentPadding >= 0 &&
             cornerRadius >= 0 &&
             tailSize >= 0,
       );
  final Widget child;
  final Color bubbleColor, borderColor;
  final double borderWidth, contentPadding, cornerRadius, tailSize;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BubblePainter(
      bubbleColor,
      borderColor,
      borderWidth,
      cornerRadius,
      tailSize,
    ),
    child: Padding(
      padding: EdgeInsets.only(bottom: tailSize),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(contentPadding),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(cornerRadius),
            child: child,
          ),
        ),
      ),
    ),
  );
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter(
    this.fill,
    this.border,
    this.width,
    this.radius,
    this.tail,
  );
  final Color fill, border;
  final double width, radius, tail;
  @override
  bool hitTest(Offset position) => false;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height - tail;
    final half = math.min(tail / 2, w / 2);
    final r = math.min(radius, math.min(h / 2, w / 2 - half));
    final path = Path()
      ..moveTo(r, 0)
      ..lineTo(w - r, 0)
      ..arcToPoint(Offset(w, r), radius: Radius.circular(r))
      ..lineTo(w, h - r)
      ..arcToPoint(Offset(w - r, h), radius: Radius.circular(r))
      ..lineTo(w / 2 + half, h)
      ..lineTo(w / 2, size.height)
      ..lineTo(w / 2 - half, h)
      ..lineTo(r, h)
      ..arcToPoint(Offset(0, h - r), radius: Radius.circular(r))
      ..lineTo(0, r)
      ..arcToPoint(Offset(r, 0), radius: Radius.circular(r))
      ..close();
    canvas.drawPath(path, Paint()..color = fill);
    if (width > 0)
      canvas.drawPath(
        path,
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke
          ..strokeWidth = width,
      );
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.fill != fill ||
      old.border != border ||
      old.width != width ||
      old.radius != radius ||
      old.tail != tail;
}
