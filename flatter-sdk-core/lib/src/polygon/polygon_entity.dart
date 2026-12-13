import 'polygon.dart';

abstract interface class PolygonEntityInterface<ActualPolygon> {
  ActualPolygon? get polygon;
  PolygonState get state;
  PolygonFingerPrint get fingerPrint;
}

class PolygonEntity<ActualPolygon>
    implements PolygonEntityInterface<ActualPolygon> {
  PolygonEntity({required this.polygon, required this.state})
      : fingerPrint = state.fingerPrint();

  @override
  final ActualPolygon? polygon;
  @override
  final PolygonState state;
  @override
  final PolygonFingerPrint fingerPrint;
}
