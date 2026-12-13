import 'polygon.dart';
import 'polygon_hole_union.dart';

extension PolygonUnion on PolygonState {
  PolygonState unionHoles() {
    final merged = unionHoleRings(holes);
    return identical(merged, holes) ? this : copy(id: id, holes: merged);
  }

  PolygonState union() => unionHoles();
  PolygonState unionHolesInPlace() {
    final merged = unionHoleRings(holes);
    if (!identical(merged, holes)) holes = merged;
    return this;
  }
}
