import 'circle.dart';

abstract interface class CircleCapableInterface {
  Future<void> compositionCircles(List<CircleState> data);
  Future<void> updateCircle(CircleState state);
  bool hasCircle(CircleState state);
  void setOnCircleClickListener(OnCircleEventHandler? listener);
}
