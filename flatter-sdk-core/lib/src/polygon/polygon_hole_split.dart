import '../features/geo_point.dart';
import 'hole_bridge.dart';
import 'polygon_hole_piece_split.dart';
import 'polygon_hole_split_helpers.dart';
import 'polygon_winding_utils.dart';

/// Split along two horizontal bridges. If both directions are blocked,
/// use a narrow cut for that hole only.
List<List<GeoPointInterface>> splitPolygonWithHolesIntoSimpleRings(List<GeoPointInterface> outer, List<List<GeoPointInterface>> holes) {
  final open = dropClosingPoint(outer);
  if (open.length < 3) return [];
  final pieces = [ensureCounterClockwise(open)];
  final clean =
      holes.map(dropClosingPoint).where((h) => h.length >= 3).toList();
  for (final (i, hole) in clean.indexed) {
    final probe = hole.first;
    final k = pieces.indexWhere(
        (piece) => evenOddContains(piece, probe.latitude, probe.longitude));
    if (k < 0) continue;
    final split = splitPiece(pieces[k], hole, [
      for (final (j, h) in clean.indexed)
        if (i != j) h
    ]);
    if (split != null) {
      pieces.removeAt(k);
      pieces.add(ensureCounterClockwise(split.$1));
      pieces.add(ensureCounterClockwise(split.$2));
    } else {
      pieces[k] = ensureCounterClockwise(bridgeHolesIntoSingleRingWrapAware(
          pieces[k], [hole],
          separation: 1e-6));
    }
  }
  return pieces;
}
