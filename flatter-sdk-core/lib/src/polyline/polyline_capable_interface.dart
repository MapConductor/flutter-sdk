import 'polyline.dart';

abstract interface class PolylineCapableInterface {
  Future<void> compositionPolylines(List<PolylineState> data);
  Future<void> updatePolyline(PolylineState state);
  bool hasPolyline(PolylineState state);
  void setOnPolylineClickListener(OnPolylineEventHandler? listener);
}
