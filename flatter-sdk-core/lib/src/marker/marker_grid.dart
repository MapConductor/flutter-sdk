import 'dart:math' as math;
import '../features/geo_point.dart';

/// Arithmetic for the marker index's two hemispheres and their square cells.
abstract final class MarkerGrid {
  static const GRID_DEPTH = 18;

  static double cellSize(int level) => 180 / rows(level);
  static int rows(int level) => 1 << level;
  static int columns(int level) => 1 << (level + 1);

  static int? levelForSeparation(double separation) {
    for (var level = 0; level <= GRID_DEPTH; level++) {
      if (cellSize(level) <= separation) return level;
    }
    return null;
  }

  static int queryLevel(double latSpan, double lonSpan) {
    final area = math.max(lonSpan, 1e-12) * math.max(latSpan, 1e-12);
    const budget = 32 * 32 * 180 * 180;
    var level = 0;
    var cellsPerHemisphere = 1;
    while (level < GRID_DEPTH && area * cellsPerHemisphere * 4 <= budget) {
      level++;
      cellsPerHemisphere *= 4;
    }
    while (level > 0 &&
        (lonSpan / cellSize(level) > 64 || latSpan / cellSize(level) > 64)) {
      level--;
    }
    return level;
  }

  static double eastwardSpan(double west, double east) =>
      east - west >= 360 ? 360 : (east - west) % 360;

  /// The first column and the number of columns to walk east from [west].
  static (int, int) columnWalk(
      double west, double span, int level) {
    final total = columns(level);
    final start = ((west + 180) / 360 * total).floor();
    final end = ((west + span + 180) / 360 * total).floor();
    return (start, math.min(end - start + 1, total));
  }

  static int latCell(double latitude, int level) {
    final count = rows(level);
    return ((latitude + 90) / 180 * count).floor().clamp(0, count - 1);
  }

  static int lonCell(double longitude, int level) =>
      wrap(((longitude + 180) / 360 * columns(level)).floor(), level);

  static int wrap(int lonCell, int level) => lonCell % columns(level);

  static int morton(int latCell, int lonCell, int level) {
    final count = rows(level);
    final hemisphere = lonCell ~/ count;
    return hemisphere * count * count +
        _spread(latCell) * 2 +
        _spread(lonCell % count);
  }

  // Use arithmetic for the 37-bit key, including on Dart's JavaScript target.
  static int _spread(int value) {
    var result = 0;
    var scale = 1;
    for (var bit = 0; bit < GRID_DEPTH; bit++) {
      result += (value % 2) * scale;
      value ~/= 2;
      scale *= 4;
    }
    return result;
  }

  static int mortonKeyFor(GeoPointInterface position) => morton(
      latCell(position.latitude, GRID_DEPTH),
      lonCell(position.longitude, GRID_DEPTH),
      GRID_DEPTH);

  static String geocell(double latitude, double longitude, int characters) {
    final level = ((characters - 1) * 2).clamp(0, GRID_DEPTH);
    final key =
        morton(latCell(latitude, level), lonCell(longitude, level), level);
    return key.toRadixString(16).padLeft(level ~/ 2 + 1, '0');
  }
}
