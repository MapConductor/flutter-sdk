import 'dart:ui' show Offset;

Offset closestPointOnSegment({
  required Offset startPoint,
  required Offset endPoint,
  required Offset testPoint,
}) {
  final x = endPoint.dx - startPoint.dx;
  final y = endPoint.dy - startPoint.dy;
  final lengthSquared = x * x + y * y;
  if (lengthSquared == 0) return startPoint;
  final ratio =
      (((testPoint.dx - startPoint.dx) * x + (testPoint.dy - startPoint.dy) * y) /
              lengthSquared)
          .clamp(0.0, 1.0);
  return Offset(startPoint.dx + ratio * x, startPoint.dy + ratio * y);
}
