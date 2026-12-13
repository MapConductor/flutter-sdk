import 'circle.dart';

abstract interface class CircleEntityInterface<ActualCircle> {
  ActualCircle? get circle;
  set circle(ActualCircle? value);
  CircleState get state;
  CircleFingerPrint get fingerPrint;
}

class CircleEntity<ActualCircle>
    implements CircleEntityInterface<ActualCircle> {
  CircleEntity({required this.circle, required this.state})
      : _applied = state.captureValues();

  @override
  ActualCircle? circle;
  @override
  final CircleState state;
  final Object _applied;

  @override
  CircleFingerPrint get fingerPrint => state.snapshotFingerPrint(_applied);

  int changeMask(CircleState next) =>
      next.changeMaskSince(_applied, identical(next, state));
}
