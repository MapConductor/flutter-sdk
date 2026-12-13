abstract interface class MapPaddingsInterface {
  double get top;
  double get left;
  double get bottom;
  double get right;
}

class MapPaddings implements MapPaddingsInterface {
  const MapPaddings({double? top, double? left, double? bottom, double? right})
      : _top = top,
        _left = left,
        _bottom = bottom,
        _right = right;

  static const Zeros = MapPaddings(top: 0, left: 0, bottom: 0, right: 0);

  final double? _top;
  final double? _left;
  final double? _bottom;
  final double? _right;

  double get top => _top ?? 0;
  double get left => _left ?? 0;
  double get bottom => _bottom ?? 0;
  double get right => _right ?? 0;

  bool get isTopSpecified => _top != null;
  bool get isLeftSpecified => _left != null;
  bool get isBottomSpecified => _bottom != null;
  bool get isRightSpecified => _right != null;

  bool get isFullySpecified =>
      isTopSpecified &&
      isLeftSpecified &&
      isBottomSpecified &&
      isRightSpecified;

  factory MapPaddings.from(MapPaddingsInterface paddings) =>
      paddings is MapPaddings
          ? paddings
          : MapPaddings(
              top: paddings.top,
              left: paddings.left,
              bottom: paddings.bottom,
              right: paddings.right,
            );

  MapPaddings resolvedOnto(MapPaddingsInterface? current) {
    if (isFullySpecified) return this;
    return MapPaddings(
      top: _top ?? current?.top ?? 0,
      left: _left ?? current?.left ?? 0,
      bottom: _bottom ?? current?.bottom ?? 0,
      right: _right ?? current?.right ?? 0,
    );
  }
}
