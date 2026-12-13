import 'dart:ui' as ui;

/// Single-color symbol in a square SVG view box.
class MapIconGlyph {
  MapIconGlyph({
    required this.id,
    required this.pathData,
    this.viewBoxSize = 24,
  }) {
    if (!RegExp(r'^[a-z0-9]+(?:[._][a-z0-9]+)*$').hasMatch(id))
      throw ArgumentError.value(id, 'id');
    if (pathData.trim().isEmpty)
      throw ArgumentError.value(pathData, 'pathData');
    if (!viewBoxSize.isFinite || viewBoxSize <= 0)
      throw ArgumentError.value(viewBoxSize, 'viewBoxSize');
  }
  final String id, pathData;
  final double viewBoxSize;
  @override
  bool operator ==(Object other) =>
      other is MapIconGlyph &&
      other.id == id &&
      other.pathData == pathData &&
      other.viewBoxSize == viewBoxSize;
  @override
  int get hashCode => Object.hash(id, pathData, viewBoxSize);
  MapIconGlyph copy({String? id, String? pathData, double? viewBoxSize}) =>
      MapIconGlyph(
        id: id ?? this.id,
        pathData: pathData ?? this.pathData,
        viewBoxSize: viewBoxSize ?? this.viewBoxSize,
      );

  // Matches the command set in android-icons/scripts/generate-icon-packs.mjs.
  ui.Path toPath() {
    final pattern = RegExp(
      r'[MLCZ]|-?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?',
    );
    if (pathData
        .replaceAll(pattern, '')
        .replaceAll(RegExp(r'[\s,]'), '')
        .isNotEmpty)
      throw FormatException('Unsupported SVG command in $id');
    final tokens = pattern.allMatches(pathData).map((m) => m[0]!).iterator;
    double next() {
      if (!tokens.moveNext())
        throw FormatException('Missing coordinate in $id');
      final n = double.parse(tokens.current);
      if (!n.isFinite) throw FormatException('Nonfinite coordinate in $id');
      return n;
    }

    final path = ui.Path();
    while (tokens.moveNext()) {
      switch (tokens.current) {
        case 'M':
          path.moveTo(next(), next());
        case 'L':
          path.lineTo(next(), next());
        case 'C':
          path.cubicTo(next(), next(), next(), next(), next(), next());
        case 'Z':
          path.close();
        default:
          throw FormatException('Expected SVG command in $id');
      }
    }
    return path;
  }
}
