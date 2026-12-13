import 'ground_image.dart';

abstract interface class GroundImageEntityInterface<ActualGroundImage> {
  ActualGroundImage get groundImage;
  GroundImageState get state;
  GroundImageFingerPrint get fingerPrint;
}

class GroundImageEntity<ActualGroundImage>
    implements GroundImageEntityInterface<ActualGroundImage> {
  GroundImageEntity({required this.groundImage, required this.state})
      : fingerPrint = state.fingerPrint();

  @override
  final ActualGroundImage groundImage;
  @override
  final GroundImageState state;
  @override
  final GroundImageFingerPrint fingerPrint;
}
