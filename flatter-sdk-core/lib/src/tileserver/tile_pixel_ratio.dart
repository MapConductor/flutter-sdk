import 'dart:math' as math;

const maxTilePixelRatio = 2;

int tilePixelRatio([double? devicePixelRatio]) {
  if (devicePixelRatio == null ||
      !devicePixelRatio.isFinite ||
      devicePixelRatio <= 1) return 1;
  return math.min(devicePixelRatio, maxTilePixelRatio).ceil();
}

String tilePixelRatioSuffix(int? pixelRatio) =>
    pixelRatio != null && pixelRatio > 1 ? '@${pixelRatio}x' : '';

final _ratioPattern = RegExp(r'^@(\d+)x$');

int parseTilePixelRatio(String? suffix) {
  final value =
      suffix == null ? null : _ratioPattern.firstMatch(suffix)?.group(1);
  return value == null ? 1 : (double.parse(value).clamp(1, 3)).toInt();
}
