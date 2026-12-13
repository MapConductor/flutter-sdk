import '../features/geo_point.dart';
import '../marker/marker.dart';
import '../projection/projection_interface.dart';
import 'hex_geocell_impl.dart';

abstract interface class HexGeocellInterface {
  ProjectionInterface get projection;
  int get baseHexSideLength;

  HexCoord latLngToHexCoord(
      {required GeoPointInterface position, required double zoom});

  HexCell latLngToHexCell(
      {required GeoPointInterface position, required double zoom});

  GeoPointInterface hexToLatLngCenter({
    required HexCoord coord,
    required double latHint,
    required double zoom,
  });

  String hexToCellId({required HexCoord coord, required double zoom});

  List<GeoPointInterface> hexToPolygonLatLng({
    required HexCoord coord,
    required double latHint,
    required double zoom,
  });

  HexCell enclosingCellOf(
      {required List<MarkerState> points, required double zoom});

  Set<IdentifiedHexCell> hexCellsForPointsWithId(
      {required List<MarkerState> points, required double zoom});

  int hexDistance({required HexCoord a, required HexCoord b});

  List<HexCoord> hexRange({required HexCoord center, required int radius});
}
