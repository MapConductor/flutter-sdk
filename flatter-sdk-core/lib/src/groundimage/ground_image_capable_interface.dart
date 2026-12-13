import 'ground_image.dart';

abstract interface class GroundImageCapableInterface {
  Future<void> compositionGroundImages(List<GroundImageState> data);
  Future<void> updateGroundImage(GroundImageState state);
  bool hasGroundImage(GroundImageState state);
  void setOnGroundImageClickListener(OnGroundImageEventHandler? listener);
}
