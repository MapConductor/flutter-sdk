import 'package:flatter_sdk_core/flatter_sdk_core.dart';
import '../maplibre_shape_overlay_renderer.dart' show MapLibreActualGroundImage;
import 'maplibre_ground_image_overlay_renderer.dart';

class MapLibreGroundImageController
    extends GroundImageController<MapLibreActualGroundImage> {
  MapLibreGroundImageController({required this.renderer})
    : super(
        groundImageManager: GroundImageManager<MapLibreActualGroundImage>(),
        renderer: renderer,
      );

  @override
  final MapLibreGroundImageOverlayRenderer renderer;

  /// Puts every ground image back after the style was replaced.
  Future<void> reapplyStyle() async {
    final states = [
      for (final entity in groundImageManager.allEntities()) entity.state,
    ];
    if (states.isEmpty) return;

    final addParams = [
      for (final state in states)
        GroundImageOverlayRendererInterfaceAddParamsInterface(state: state),
    ];

    final handles = await renderer.onAdd(addParams);
    for (final (index, handle) in handles.indexed) {
      if (handle == null) continue;
      groundImageManager.registerEntity(
        GroundImageEntity(groundImage: handle, state: states[index]),
      );
    }
    await renderer.onPostProcess();
  }
}
