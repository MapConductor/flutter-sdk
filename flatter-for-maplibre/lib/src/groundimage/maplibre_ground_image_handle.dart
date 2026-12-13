import 'package:flatter_sdk_core/flatter_sdk_core.dart';

typedef AppliedGroundImage = ({int bounds, int image, int opacity});

class MapLibreGroundImageHandle {
  MapLibreGroundImageHandle(GroundImageState state)
    : sourceId = 'mc-gimg-src-${_toStyleIdPart(state.id)}',
      layerId = 'mc-gimg-lyr-${_toStyleIdPart(state.id)}',
      applied = _snapshot(state.fingerPrint());
  final String sourceId, layerId;
  final AppliedGroundImage applied;
  static AppliedGroundImage _snapshot(GroundImageFingerPrint f) =>
      (bounds: f.bounds, image: f.image, opacity: f.opacity);

  static String _toStyleIdPart(String id) =>
      id.replaceAll(RegExp(r'[^\p{L}\p{N}_-]', unicode: true), '_');
}
