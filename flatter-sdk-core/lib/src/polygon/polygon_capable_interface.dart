import 'polygon.dart';

abstract interface class PolygonCapableInterface {
  Future<void> compositionPolygons(List<PolygonState> data);
  Future<void> updatePolygon(PolygonState state);
  bool hasPolygon(PolygonState state);
  void setOnPolygonClickListener(OnPolygonEventHandler? listener);
}
